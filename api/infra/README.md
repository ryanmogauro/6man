# Deploying the Bird API

ECS Fargate behind an Application Load Balancer, deployed from GitHub Actions on
every push to `main`.

The stack is one Terraform configuration plus the `api-ci.yml` and `deploy-api.yml`
workflows in the repository root. You apply the
Terraform yourself with admin credentials.

The account ID in `versions.tf` (state bucket) and `.github/workflows/deploy-api.yml`
(role ARN) belongs to the original deployment. Replace it with yours.

## Why this shape

**One task, not two.** `cmd/server/main.go` starts a `Hub` holding live game
state in memory, a game poller on a 3s tick and an odds poller on 20s. A second
task would be a second poller against BallDontLie and a second writer racing on
the same rows.
`desired_count` has a validation rule to keep it at 1.

**An ALB, not API Gateway.** `/ws/games` and `/ws/games/:id` need WebSockets,
which an ALB forwards natively.

**Idle timeout 300s, not the default 60.** `internal/live/client.go` pings
clients every 54s against a 60s `pongWait`. Six seconds of margin against a 60s
idle timeout is how you get WebSocket drops nobody can reproduce.

**Public subnets, no NAT Gateway.** The task gets a public IP for egress —
Supabase, BallDontLie, AWS APIs, the ECR pull — and its security group accepts
traffic only from the load balancer. A NAT Gateway would be about $32/month for
the same outcome.

## What it costs

Roughly **$40/month**: ~$18 Fargate at 0.5 vCPU / 1 GB, ~$18–22 for the ALB,
$0.50 for the hosted zone, a couple of dollars for ECR and logs. Dropping to
0.25 vCPU / 0.5 GB saves about $9.

## Prerequisites

- AWS credentials with admin rights.
- Terraform >= 1.10 — the S3 backend uses native state locking.
- Docker, only if you want to push the first image by hand.
- A domain you control, and whether its DNS is in Route 53.

---

## 1. State bucket

Terraform's own state has to live somewhere before `init` will run.

```bash
aws s3api create-bucket \
  --bucket bird-terraform-state-<account-id> \
  --region us-east-1

aws s3api put-bucket-versioning \
  --bucket bird-terraform-state-<account-id> \
  --versioning-configuration Status=Enabled

aws s3api put-public-access-block \
  --bucket bird-terraform-state-<account-id> \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

Versioning is not optional in spirit: it is the only way back from a corrupted
state file. To skip remote state entirely, delete the `backend` block in
`versions.tf` and keep `terraform.tfstate` safe yourself.

## 2. Variables

```bash
cd api/infra
cp terraform.tfvars.example terraform.tfvars
```

Set `api_hostname` to the name the iOS app will use — a subdomain such as
`api.yourdomain.com`, not the bare domain. A bare domain cannot be a CNAME, so
pointing one at a load balancer needs Route 53's alias records; a subdomain
works wherever the DNS lives.

`github_repository` names the repository allowed to deploy. Print the value for
yours with:

```bash
gh api repos/<owner>/<repo> --jq '"\(.owner.login)@\(.owner.id)/\(.name)@\(.id)"'
```

`route53_zone_id` decides who manages the two records this needs. Three ways to
go, least disruptive first:

- **Leave it empty and add two records at the registrar.** Works with any DNS
  host, Squarespace included: a CNAME to validate the certificate (step 3), and
  a CNAME pointing the hostname at the load balancer (step 5). Nothing else on
  the domain changes.
- **Delegate only the subdomain to Route 53.** Create a hosted zone for
  `api.yourdomain.com` by itself, then add its four nameservers at the registrar
  as NS records on the `api` host. Terraform owns everything under that name
  from then on, renewals included. The bare domain stays put, so an existing
  site and its MX records are never in the blast radius. $0.50/month.
- **Move the whole domain's DNS to Route 53.** Only worth it if nothing else
  uses the domain. Repointing nameservers means every existing record — site,
  MX, SPF, DKIM — has to be re-created in Route 53 first, or mail and the
  website break the moment it propagates.

For the middle option:

```bash
aws route53 create-hosted-zone \
  --name api.yourdomain.com \
  --caller-reference "bird-api-$(date +%s)" \
  --query '{Id: HostedZone.Id, NS: DelegationSet.NameServers}'
```

`Id` without its `/hostedzone/` prefix is `route53_zone_id`. The four `NS`
values are what go at the registrar.

`vpc_id` is optional and defaults to the account's default VPC. Set it anyway if
you are applying with narrow credentials: reading the default VPC needs
`ec2:DescribeVpcAttribute`, which is more than `ec2:DescribeVpcs`, and the plan
fails on that alone.

```bash
terraform init
```

## 3. Certificate and registry first

An ALB listener will not accept a certificate that is still pending validation,
so the certificate has to exist and be validated before the rest can apply.

```bash
terraform apply -target=aws_acm_certificate.api -target=aws_ecr_repository.api
```

If `route53_zone_id` is empty, this prints the record to add at your registrar:

```bash
terraform output acm_validation_record
```

Add that CNAME. The `name` comes back as a full name ending in the domain, with
a trailing dot, but most registrar forms — Squarespace's included — take only
the part in front and append the rest themselves. So
`_x1y2.api.yourdomain.com.` is entered as `_x1y2.api`. Pasting the whole value
creates `_x1y2.api.yourdomain.com.yourdomain.com` and validation stays pending
forever.

Then wait for `Status: ISSUED`:

```bash
aws acm list-certificates \
  --query "CertificateSummaryList[?DomainName=='<api_hostname>'].Status" \
  --output text
```

With `route53_zone_id` set, there is nothing to do — validation lands in a
minute or two on its own.

## 4. Secrets

Seven parameters, read by the task at launch. Terraform references them by ARN and
never reads their values, so nothing secret reaches the state file.

Generate `API_WRITE_KEY`:

```bash
aws ssm put-parameter --name /bird-api/API_WRITE_KEY --type SecureString \
  --value "$(openssl rand -base64 32)" --overwrite
```

Read it back with `aws ssm get-parameter --name /bird-api/API_WRITE_KEY
--with-decryption --query Parameter.Value --output text` when you need to send
a request. Put the same value in your local `.env` so writes work against a
local server too.

Then enter the others, using the same values as your local `.env`:

```bash
for key in BDL_API_KEY SUPABASE_STRING SUPABASE_KEY SUPABASE_URL REDDIT_CLIENT_ID REDDIT_CLIENT_SECRET; do
  read -rs -p "$key: " value && echo
  aws ssm put-parameter --name "/bird-api/$key" --type SecureString --value "$value" --overwrite >/dev/null
  unset value
done
```

`SUPABASE_URL` is a project endpoint rather than a credential. It travels with
the secrets so that nothing Supabase-related has to be typed into a tfvars file.

Do this before step 5: it is also what creates the account's `alias/aws/ssm`
key, if SecureString has never been used here.

## 5. Everything else

```bash
terraform apply
```

The service comes up pointing at an image tag that does not exist yet, so it
will not place a task and the load balancer answers 503. That is expected — the
first deploy fixes it, and it means the pipeline is proven end to end rather than
by a hand-built image.

```bash
terraform output
```

Keep `api_url` and `github_deploy_role_arn`. The role ARN is already written into
`.github/workflows/deploy-api.yml`; check they match.

With `route53_zone_id` empty, this is also where the hostname gets pointed at the
load balancer. One more record wherever the domain's DNS lives:

- type: `CNAME`
- host: the part before the domain, e.g. `api`
- value: the `alb_dns_name` output

A CNAME rather than an A record because an ALB's addresses change underneath it;
never pin the ones it has today. Leave step 3's validation CNAME in place as
well — ACM re-reads it at every renewal, so removing it once the certificate is
issued kills the certificate a year later.

## 6. First deploy

Merge a change under `api/` to `main` (or run the workflow by hand). That runs `deploy-api.yml`, which builds the
image, pushes it to ECR, registers a task definition and waits for the service
to go stable.

```bash
curl -sS https://<api_hostname>/healthz    # {"status":"ok"}
aws logs tail /ecs/bird-api --follow
```

Optionally set an `API_HOSTNAME` repository variable in GitHub, and every future
deploy will curl `/healthz` itself before reporting green.

### If you would rather see it serve before trusting CI

```bash
aws ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com

# --platform matters. Your Mac is arm64 and the task definition is X86_64;
# without it the task dies with an exec format error.
docker build --platform linux/amd64 \
  -t <account-id>.dkr.ecr.us-east-1.amazonaws.com/bird-api:bootstrap .

docker push <account-id>.dkr.ecr.us-east-1.amazonaws.com/bird-api:bootstrap
aws ecs update-service --cluster bird --service bird-api --force-new-deployment
```

The emulated build takes a few minutes. GitHub's runners are amd64, so CI builds
natively and never needs this.

## 7. Point your client at it

Use `https://<api_hostname>` as the client's base URL.

---

## Authentication

Reads are public. The two routes that write are behind a shared secret:

```bash
curl -X POST https://<api_hostname>/news/articles \
  -H "X-API-Key: $API_WRITE_KEY" \
  -H 'Content-Type: application/json' \
  -d '{"title": "...", "link": "...", "is_featured": true}'
```

Guarded: `POST /games/:id/highlights` and `POST /news/articles`. Without the
header they return 401, and if `API_WRITE_KEY` is unset in the environment they
return 503 — `handlers.RequireWriteKey` fails closed, so a missing parameter
cannot quietly reopen them.

**`POST /games/:id/detailed` is deliberately not guarded.** It is a read that
takes a JSON body, and the iOS app calls it on every game screen. The HTTP
method is not a reliable guide to which routes change data here.

`POST /news/articles` was the one worth closing first: it calls
`ClearFeaturedArticles()` before inserting, so an anonymous caller could wipe
every featured flag in the table.

If this ever needs more than one caller with separate credentials, the shared
secret is the wrong shape and the next step is an ALB listener rule or WAF in
front of it. For maintainer tooling it is enough.

## Operating it

```bash
# Logs
aws logs tail /ecs/bird-api --follow

# What is running
aws ecs describe-services --cluster bird --services bird-api \
  --query 'services[0].{desired:desiredCount,running:runningCount,taskDef:taskDefinition}'

# Restart without a code change
aws ecs update-service --cluster bird --service bird-api --force-new-deployment

# Roll back to an earlier task definition revision
aws ecs list-task-definitions --family-prefix bird-api --sort DESC --max-items 5
aws ecs update-service --cluster bird --service bird-api --task-definition bird-api:<N>
```

A rollback by `update-service` sticks: the service ignores Terraform's
`task_definition` after creation, so `terraform apply` will not undo it. The next
push to `main` will, which is usually what you want.

## Tearing it down

Set `enable_deletion_protection = false`, apply, then destroy. ECR will refuse
to delete a repository with images in it unless you empty it first.

```bash
terraform apply -var enable_deletion_protection=false
terraform destroy
```

The state bucket and the SSM parameters are not managed here and survive.

## What is deliberately not here

**Redundancy for the HTTP API.** Only the hub, the pollers and `/ws/*` have to be
a singleton; every other handler is stateless. The next step is two services
behind the same load balancer, from the same image: a path rule sending `/ws/*`
to a one-task hub and everything else to a two-task API. That removes the single
point of failure without touching the live-state design.

**Integration tests in the deploy path.** `make test-integration` hits the live
Supabase database. `deploy-api.yml` runs `go vet -tags=integration` so those files
still have to compile, but does not run them.

**Image caching in CI.** Every build re-downloads the Go modules, costing a
minute or two. `docker/build-push-action` with a `gha` cache fixes it when the
wait starts to grate.

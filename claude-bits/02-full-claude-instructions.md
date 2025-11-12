This workspace contains a containerised web app with a postgres database. It's
still in proof of concept stage, and has no cloud infrastructure yet.

Create AWS infrastructure for this app using CDK. Don't deploy anything, just
write the CDK code. Since we're in proof of concept stage, ignore CI/CD,
comprehensive security, disaster recovery, observability. We'll do these things
later.

Follow these specs. Use AWS best practices for any missing details.

# specs

## CDK language
- use typescript for CDK

## networking
- single VPC
- two AZs
- public ALB
- no custom domain, use amazon-managed certificate with automated renewal
- terminate TLS outside of web app, so that web app only deals with plain HTTP
- per AZ:
    - subnet for ECS tasks
    - separate subnet for database

## networking review
- do ecs tasks need egress? maybe make them isolated for now

## HTTPS
- figure out how to add HTTPS termination at the load balancer. or even if
  that's a good idea. how is this usually done?

## containers
The web app code produces two containers: one that runs the web app, another
that runs database migrations.

- enable image scanning on push
- retain last 10 images, delete untagged images after 7 days
- use ECS fargate
- web app task
    - CPU: 512-1024 (0.5-1 vCPU) - adjust based on load testing
    - memory: 512MB
    - web app runs on port 5000
    - health check is at /health
- database migration task
    - CPU: 512-1024 (0.5-1 vCPU) - adjust based on load testing
    - memory: 512MB

## database
- use smallest instance size
- writer instance in one AZ, read replica in other AZ, automatic failover
    - todo: does this make sense?
- automated backups with 7 day retention
- backup overnight
- encrypted at rest and in transit
- automatic credential rotation

## CI/CD
Do not write any CI/CD infrastructure. This will be handled later. Instead,
provide the scripts listed below.

## ops
Write scripts that do each of the following tasks. These scripts can be used for
manual ops, and CI/CD pipelines when we eventually need them.

Tasks:
- stop web app (allow existing requests to complete before stopping)
- start web app
- revert web app to previous version
- run db migrations
- build container images
- deploy the latest web app. Ensure no downtime (change the existing CDK
  infrastructure if needed).
- stop db
- start db
- snapshot db
- restore db from snapshot
- restore db from backup. todo: are backups different to snapshots?

## security
We'll implement these later:

- WAF
- VPC flow logs
- GuardDuty
- CloudTrail audit logs

## observability
- 7 day log retention
- log group per service
- no alarms: we'll add these later

We're in proof of concept stage, but we want to load test the app.Create
dashboard(s) that show the following, unless AWS already has ready-made
dashboards:

- ALB: request count, latency, HTTP response code counts
- ECS: CPU utilisation, memory utilisation, task count
- RDS: CPU utilisation, connection count, IOPS, memory usage, disk queue depth

Create any metrics you need for these.

Modify ./infra/cdk/lib/orgcat-stack.ts to do the following:

- terminate HTTPS at the ALB, forward traffic to ecs on port 80
- automate certificates and renewal with AWS certificate manager
- no custom domain, use amazon-managed certificate with automated renewal
- don't listen on port 80 on the ALB

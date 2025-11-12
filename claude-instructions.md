Add a VPC to the AWS infrastructure. Follow these specs:

- single VPC
- two AZs
- public ALB
- no custom domain, use amazon-managed certificate with automated renewal
- terminate TLS outside of web app, so that web app only deals with plain HTTP
- per AZ:
    - subnet for ECS tasks
    - separate subnet for database

Don't add any ECS or database infrastructure - just focus on networking.
If there's any missing info, ask me. Use AWS best practices.

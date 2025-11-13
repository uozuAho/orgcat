Add the web application server to the infrastructure, using ECS.

Use the following specs:

- use ECS fargate
- service, always on, at least two containers running
- CPU: 1024: 1 vCPU
- memory: 512MB
- web app runs on port 5000 (change ALB forwarding and other infrastructure if
  necessary)
- health check is at /health

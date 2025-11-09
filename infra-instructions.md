Write a plan for building AWS infrastructure for this web app. I want a typical
ECS-based infrastructure, using up-to-date AWS best practices for deployability,
availability, redundancy, backup, security, monitoring, and any other important
practices. I want to use AWS CDK for infrastructure code. Don't write any CDK
code yet, I just want a plan for implementing the infrastructure.

Assume the app server code is complete and ready to deploy. Don't read the code
unless there's something you really need to know. Assume it has endpoints you
need, such as healthchecks, and more.

Information about this web app:

The web app is built with dotnet core 8 webapp with razor pages. This means no
separate javascript frontend. HTML is served from the backend. Storage is a
postgres database.

The app server code contains a Dockerfile for the app server, and another
Dockerfile for an app that runs database migrations. The database migrations
container should run whenever new code is deployed. It should run before the new
web app containers are started.

Write your plan to claude-infra-plan.md. Again, do not write any CDK - I just
want a plan for implementing the infrastructure.

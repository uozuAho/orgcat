This workspace contains a containerised web app with a postgres database. It's
still in proof of concept stage, and I am in the process of creating AWS
infrastructure using CDK.

The infrastructure code is in infra/cdk, using typescript. The main
infrastructure stack is at infra/cdk/lib/orgcat-stack.ts.

The application code is in src/. The application Dockerfile is at
src/Dockerfile.

Database schema are managed by a database migration application which is built
as a container image. The migration application Dockerfile is at
src/Dockerfile_migrations.

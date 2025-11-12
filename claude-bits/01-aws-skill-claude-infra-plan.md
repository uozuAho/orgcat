# AWS Infrastructure Plan for OrgCat Web Application

Claude + AWS skills and MCPs.

NOTE: claude didn't seem to use any skills/MCPs etc. (?) when writing this.

# My summary and review
- difference: VPC endpoints. What are these, why?
- meh, got bored. both seem same-ish

## Overview
This plan outlines a production-ready AWS infrastructure for the OrgCat dotnet
core 8 web application using ECS (Elastic Container Service) with best practices
for deployability, availability, redundancy, backup, security, and monitoring.

## Architecture Summary
- **Compute**: ECS Fargate for containerized application hosting
- **Database**: Amazon RDS for PostgreSQL with Multi-AZ deployment
- **Load Balancing**: Application Load Balancer (ALB)
- **Networking**: Multi-AZ VPC with public and private subnets
- **Container Registry**: Amazon ECR for Docker images
- **Deployment**: AWS CodeDeploy for blue/green deployments with pre-deployment
  migration tasks
- **Infrastructure as Code**: AWS CDK (TypeScript or Python)

---

## 1. Networking Infrastructure

### VPC Configuration
- **VPC**: Single VPC with CIDR block (e.g., 10.0.0.0/16)
- **Availability Zones**: Minimum 2 AZs for high availability (3 preferred)
- **Subnets**:
  - **Public Subnets**: 2-3 subnets (one per AZ) for ALB and NAT Gateways
  - **Private Subnets**: 2-3 subnets (one per AZ) for ECS tasks
  - **Database Subnets**: 2-3 isolated subnets (one per AZ) for RDS

### Network Security
- **Internet Gateway**: For public subnet internet access
- **NAT Gateways**: One per AZ in public subnets for outbound traffic from
  private subnets (high availability)
- **VPC Endpoints**:
  - S3 Gateway Endpoint (cost-effective)
  - ECR API and DKR endpoints (PrivateLink)
  - CloudWatch Logs endpoint (PrivateLink)
  - Secrets Manager endpoint (PrivateLink)
- **Network ACLs**: Default allow, rely primarily on security groups

---

## 2. Container Infrastructure

### Amazon ECR (Elastic Container Registry)
- **Repositories**:
  - `orgcat-app`: Main application container
  - `orgcat-migrations`: Database migration container
- **Configuration**:
  - Enable image scanning on push for vulnerability detection
  - Enable encryption at rest using AWS KMS
  - Lifecycle policies to retain last 10 images and delete untagged images after
    7 days
  - Cross-region replication (optional, for DR strategy)

### ECS Cluster
- **Cluster Type**: ECS Fargate (serverless, no EC2 management)
- **Container Insights**: Enable for monitoring and metrics
- **Capacity Providers**: Fargate and Fargate Spot for cost optimization

### Task Definitions

#### Application Task Definition
- **CPU**: 512-1024 (0.5-1 vCPU) - adjust based on load testing
- **Memory**: 1024-2048 MB - adjust based on dotnet app requirements
- **Network Mode**: awsvpc (required for Fargate)
- **Container**:
  - Image: From ECR `orgcat-app` repository
  - Port mapping: Container port (e.g., 8080 or 5000 for dotnet)
  - Health check: HTTP GET to /health or equivalent endpoint
  - Environment variables: Non-sensitive configuration
  - Secrets: Database credentials, connection strings from Secrets Manager
- **Logging**: CloudWatch Logs with log retention policy (30-90 days)
- **Execution Role**: IAM role for pulling images and accessing secrets
- **Task Role**: IAM role for application permissions (S3, SES, etc. if needed)

#### Migration Task Definition
- **CPU**: 256-512 (smaller than app)
- **Memory**: 512-1024 MB
- **Network Mode**: awsvpc
- **Container**:
  - Image: From ECR `orgcat-migrations` repository
  - Command: Run migrations and exit
  - Environment variables: Database connection info from Secrets Manager
  - Timeout: Set task stop timeout appropriately
- **Logging**: CloudWatch Logs for migration audit trail
- **Execution Role**: Same as app execution role
- **Task Role**: Minimal permissions needed for migrations

### ECS Service
- **Service Type**: Fargate
- **Desired Count**: Minimum 2 tasks across multiple AZs
- **Deployment Configuration**:
  - **Type**: Blue/Green deployment with CodeDeploy
  - **Minimum Healthy Percent**: 100 (maintain capacity during deployments)
  - **Maximum Percent**: 200 (allows new tasks before terminating old)
- **Load Balancing**: Integrated with Application Load Balancer
- **Service Discovery**: AWS Cloud Map (optional, for service-to-service
  communication)
- **Health Check Grace Period**: 60-120 seconds for application startup
- **Auto Scaling**: Target tracking scaling policies

---

## 3. Load Balancing

### Application Load Balancer (ALB)
- **Type**: Application Load Balancer (Layer 7)
- **Scheme**: Internet-facing
- **Subnets**: Deployed in public subnets across multiple AZs
- **Security Group**:
  - Inbound: HTTPS (443) from 0.0.0.0/0, HTTP (80) redirect to HTTPS
  - Outbound: To ECS security group on application port

### Target Groups
- **Primary Target Group**: For blue environment
- **Secondary Target Group**: For green environment (used during deployments)
- **Health Check**:
  - Path: /health or appropriate health check endpoint
  - Interval: 30 seconds
  - Timeout: 5 seconds
  - Healthy threshold: 2
  - Unhealthy threshold: 3
  - Success codes: 200
- **Deregistration Delay**: 30 seconds (or appropriate for graceful shutdown)

### Listeners
- **HTTPS Listener (443)**:
  - SSL/TLS certificate from ACM (AWS Certificate Manager)
  - Security policy: ELBSecurityPolicy-TLS13-1-2-2021-06 (TLS 1.3 and 1.2)
  - Forward to primary target group
- **HTTP Listener (80)**:
  - Redirect to HTTPS

### DNS and SSL/TLS
- **Route 53**: Hosted zone for domain management
- **ACM Certificate**:
  - Request/import SSL certificate for domain
  - Enable automatic renewal
  - Alias record pointing to ALB

---

## 4. Database Infrastructure

### Amazon RDS for PostgreSQL
- **Engine**: PostgreSQL (latest compatible version with application)
- **Deployment**: Multi-AZ for high availability and automatic failover
- **Instance Class**: Start with db.t4g.medium or db.r6g.large (based on
  workload)
- **Storage**:
  - Type: General Purpose SSD (gp3) for cost-effectiveness
  - Allocated: Start with 100 GB
  - Enable storage autoscaling (max 1000 GB)
- **Subnets**: DB subnet group across multiple AZs (isolated subnets)
- **Security Group**:
  - Inbound: PostgreSQL port (5432) only from ECS security group
  - Outbound: None needed (RDS managed)

### Database Configuration
- **Backup**:
  - Automated backups: 7-day retention (adjust based on requirements)
  - Backup window: During low-traffic period
  - Enable backup replication to another region (optional, for DR)
- **Maintenance**:
  - Maintenance window: During low-traffic period
  - Enable auto minor version upgrades
- **Monitoring**:
  - Enhanced Monitoring: Enable with 60-second granularity
  - Performance Insights: Enable with 7-day retention
- **Encryption**:
  - Enable encryption at rest using AWS KMS
  - Enable encryption in transit (SSL/TLS connections)
- **Parameter Group**: Custom parameter group for PostgreSQL tuning
- **Option Group**: If needed for extensions

### Database Credentials
- **Secrets Manager**:
  - Store master credentials
  - Enable automatic rotation (30-90 days)
  - Application reads connection string from Secrets Manager

---

## 5. Deployment Strategy

### CI/CD Pipeline Overview
The deployment process will use AWS native services to implement blue/green
deployments with pre-deployment database migrations.

### CodePipeline Structure
- **Source Stage**: GitHub/CodeCommit repository webhook trigger
- **Build Stage**: CodeBuild
- **Deploy Stage**: CodeDeploy with pre-traffic hook

### CodeBuild
- **Build Projects**:
  1. **App Build**: Build app container, push to ECR `orgcat-app`
  2. **Migration Build**: Build migrations container, push to ECR
     `orgcat-migrations`
- **Buildspec**:
  - Build Docker images
  - Run security scanning
  - Tag images appropriately (commit SHA, latest)
  - Push to ECR
  - Generate imagedefinitions.json or taskdef.json

### CodeDeploy Configuration
- **Deployment Type**: Blue/Green
- **Compute Platform**: ECS
- **Traffic Shifting**:
  - **Option 1**: All-at-once (immediate cutover after validation)
  - **Option 2**: Canary (10% for 5 minutes, then 100%)
  - **Option 3**: Linear (increase by 10% every minute)
- **Deployment Hooks**:
  - **BeforeInstall**: Run database migrations using Lambda
  - **AfterAllowTestTraffic**: Run smoke tests (optional)

### Database Migration Strategy
**Pre-Deployment Migration Hook (Recommended Approach)**:

1. **Lambda Function**:
   - Triggered by CodeDeploy BeforeInstall lifecycle hook
   - Uses ECS RunTask API to execute migration task
   - Waits for task completion and checks exit code
   - Reports success/failure back to CodeDeploy
   - On failure: Deployment stops, no traffic shift occurs

2. **Migration Task Execution**:
   - Lambda launches migration ECS task in private subnet
   - Task runs database migrations
   - Task exits with success (0) or failure (non-zero) code
   - CloudWatch Logs captures all migration output

3. **Safeguards**:
   - Migrations run in transaction where possible
   - Backward-compatible schema changes
   - Timeout protection (Lambda max 15 minutes)
   - Retry logic with exponential backoff
   - Migration task uses same VPC/subnet as app for DB access

**Alternative Simpler Approach** (if Lambda complexity is unwanted):
- Use ECS Deployment Circuit Breaker
- Create a separate ECS service for migrations that runs before deployment
- Use AWS Step Functions to orchestrate migration → deployment sequence

### Rollback Strategy
- **Automatic Rollback**:
  - Enable rollback on deployment failure
  - Enable rollback on CloudWatch alarm threshold breach
- **Manual Rollback**: Previous task definition revision retained
- **Database Rollback**: Maintain point-in-time recovery capability

---

## 6. Security

### IAM Roles and Policies

#### ECS Task Execution Role
- Permissions:
  - Pull images from ECR
  - Write logs to CloudWatch
  - Read secrets from Secrets Manager
  - Decrypt KMS keys for secrets

#### ECS Task Role (Application)
- Permissions:
  - Access to S3 buckets (if needed)
  - Access to SES (if email needed)
  - Any other AWS services the app uses

#### CodeBuild Service Role
- Permissions:
  - Push to ECR
  - Read/write to S3 (artifacts)
  - CloudWatch Logs

#### CodeDeploy Service Role
- Permissions:
  - Update ECS services
  - Manage ALB target groups
  - Invoke Lambda functions (for hooks)

#### Lambda Execution Role (Migration Hook)
- Permissions:
  - Run ECS tasks
  - Pass IAM roles
  - CloudWatch Logs
  - Read from Secrets Manager

### Security Groups

#### ALB Security Group
- Inbound: 80, 443 from 0.0.0.0/0
- Outbound: Application port to ECS security group

#### ECS Security Group
- Inbound: Application port from ALB security group
- Outbound: 443 to 0.0.0.0/0 (for VPC endpoints), 5432 to RDS security group

#### RDS Security Group
- Inbound: 5432 from ECS security group only
- Outbound: None

### Secrets Management
- **AWS Secrets Manager**:
  - Database master credentials
  - Application connection string
  - Any API keys or third-party credentials
- **Parameter Store** (optional, for non-sensitive config):
  - Application configuration values
  - Feature flags

### Additional Security Measures
- **WAF (Web Application Firewall)**: Attach to ALB
  - AWS Managed Rules for common vulnerabilities
  - Rate limiting rules
  - Geo-blocking if needed
- **KMS Keys**:
  - Separate keys for different resources (ECR, RDS, Secrets Manager)
  - Enable automatic key rotation
- **VPC Flow Logs**: Enable for network traffic analysis
- **GuardDuty**: Enable for threat detection
- **Security Hub**: Enable for security posture management
- **IAM Access Analyzer**: Identify overly permissive policies

---

## 7. Monitoring and Observability

### CloudWatch

#### Metrics
- **ALB Metrics**:
  - Request count
  - Target response time
  - HTTP 4xx/5xx errors
  - Healthy/unhealthy host count
- **ECS Metrics**:
  - CPU utilization
  - Memory utilization
  - Task count
  - Container Insights metrics (network, storage I/O)
- **RDS Metrics**:
  - CPU utilization
  - Database connections
  - Read/write IOPS
  - Freeable memory
  - Disk queue depth

#### Alarms
- **Critical Alarms** (PagerDuty/SNS):
  - All ECS tasks down
  - RDS CPU > 80% for 5 minutes
  - ALB 5xx errors > threshold
  - Database connection failures
  - RDS storage space < 10%
- **Warning Alarms** (Email/Slack):
  - ECS CPU > 70% for 10 minutes
  - ECS Memory > 80% for 10 minutes
  - ALB 4xx errors spike
  - RDS read latency high

#### Dashboards
- **Operational Dashboard**:
  - ALB request rate and latency
  - ECS task count and health
  - RDS connections and performance
  - Error rates across all services
- **Cost Dashboard**:
  - Daily spend by service
  - ECS Fargate vs Fargate Spot usage
  - RDS instance and storage costs

### Logging Strategy

#### Application Logs
- **CloudWatch Logs**:
  - Log group per service
  - Retention: 30-90 days (or longer for compliance)
  - Enable encryption
- **Log Format**: Structured JSON logging for easier parsing
- **Log Levels**: DEBUG, INFO, WARN, ERROR with appropriate filtering

#### Centralized Logging (Optional Enhancement)
- **CloudWatch Logs Insights**: Query and analyze logs
- **OpenSearch Service** (formerly Elasticsearch):
  - For advanced log analytics and visualization
  - Stream logs from CloudWatch to OpenSearch
  - Kibana dashboards for visualization
  - Consider cost vs benefit

#### Audit Logging
- **CloudTrail**:
  - Enable for all API calls
  - Log to S3 with encryption
  - Integrate with CloudWatch Logs for alarming
- **RDS Audit Logs**:
  - Enable PostgreSQL logging (connections, disconnections, DDL)
  - Export to CloudWatch Logs

### Distributed Tracing (Optional)
- **AWS X-Ray**:
  - Instrument application for request tracing
  - ECS task definition includes X-Ray daemon sidecar
  - Useful for identifying performance bottlenecks

---

## 8. Auto Scaling

### ECS Service Auto Scaling
- **Scaling Metrics**:
  - **Target Tracking**: CPU utilization target (e.g., 70%)
  - **Target Tracking**: Memory utilization target (e.g., 80%)
  - **Target Tracking**: ALB request count per target (e.g., 1000
    requests/target)
- **Scaling Limits**:
  - Minimum tasks: 2 (for availability)
  - Maximum tasks: 10 (adjust based on expected traffic)
- **Cooldown Periods**:
  - Scale-out: 60 seconds
  - Scale-in: 300 seconds (to avoid thrashing)

### RDS Scaling (Future Consideration)
- **Vertical Scaling**: Requires downtime, plan during maintenance window
- **Read Replicas**: Add if read-heavy workload
- **Aurora Serverless**: Consider migration for automatic scaling (future)

### Cost Optimization with Fargate Spot
- **Configuration**:
  - Use Fargate Spot for a percentage of capacity (e.g., 50%)
  - Fargate on-demand for baseline capacity
  - Spot instances can be interrupted with 2-minute warning
- **Weight Strategy**:
  - Fargate: weight 1, base 2 (always run 2 on-demand tasks)
  - Fargate Spot: weight 4 (prefer spot for additional capacity)

---

## 9. Backup and Disaster Recovery

### RDS Backup Strategy
- **Automated Backups**:
  - Daily snapshots with 7-day retention (minimum)
  - Point-in-time recovery for last 7 days
  - Backup to S3 (managed by AWS)
- **Manual Snapshots**:
  - Before major deployments or schema changes
  - Retain indefinitely until manually deleted
- **Cross-Region Backup**:
  - Copy automated snapshots to another region (e.g., weekly)
  - For disaster recovery scenario

### Application State
- **Stateless Application**:
  - ECS tasks should be stateless
  - No local storage dependency
- **Persistent Data**:
  - All persistent data in RDS
  - File uploads (if any) in S3 with versioning enabled

### Disaster Recovery Plan
- **RTO (Recovery Time Objective)**: Target 1-4 hours
- **RPO (Recovery Point Objective)**: Target 1 hour (based on automated backups)
- **DR Strategy**:
  - **Pilot Light**: Keep RDS read replica in another region
  - **Warm Standby**: Full stack in another region at reduced capacity (optional
    for critical apps)
- **Recovery Steps**:
  1. Restore RDS from snapshot in target region
  2. Deploy CDK stack in target region
  3. Update DNS to point to new region
  4. Scale up ECS service in new region

### Infrastructure Backup
- **CDK Code**: Version controlled in Git (single source of truth)
- **Configuration**: Stored in Secrets Manager and Parameter Store (backed up
  automatically)
- **Infrastructure Snapshots**: Use AWS Backup for automated RDS snapshot
  management

---

## 10. Cost Optimization

### Compute Cost Optimization
- **Fargate Spot**: Use for 50% of ECS capacity (up to 70% cost savings)
- **Right-sizing**: Start small, scale based on actual usage metrics
- **Reserved Capacity**: After 3-6 months of stable usage, consider Savings
  Plans for 20-50% savings
- **Auto Scaling**: Scale down during off-peak hours

### Database Cost Optimization
- **Instance Type**: Start with t4g (Graviton) for better price/performance
- **Storage**: Use gp3 over gp2 for better baseline performance at lower cost
- **Reserved Instances**: After 3-6 months, purchase 1-year reserved instance
  for 30-40% savings
- **Storage Optimization**: Monitor and remove old snapshots regularly

### Network Cost Optimization
- **VPC Endpoints**: Reduce NAT Gateway data transfer costs
- **Single NAT Gateway**: In non-prod, use one NAT Gateway (trade-off:
  availability)
- **CloudFront**: If serving static assets, use CloudFront CDN to reduce ALB
  costs

### Monitoring Cost Optimization
- **Log Retention**: Set appropriate retention (30-90 days, not indefinite)
- **Metrics Resolution**: Use 1-minute vs 5-minute metrics only where needed
- **Container Insights**: Evaluate cost vs value (can add 10-20% to CloudWatch
  costs)

### Development/Staging Environments
- **Separate AWS Account**: Use separate account for non-prod (easier cost
  tracking)
- **Reduced Capacity**:
  - Single AZ deployment for dev/staging
  - Single NAT Gateway
  - Smaller RDS instance (db.t4g.micro/small)
  - Minimum ECS task count: 1
- **Schedule-Based Scaling**: Stop non-prod resources outside business hours

---

## 11. CDK Stack Structure

The CDK application will be organized into logical stacks for maintainability
and reusability.

### Proposed Stack Organization

#### 1. Network Stack
- VPC with public/private/database subnets
- Internet Gateway
- NAT Gateways
- VPC Endpoints
- Security Groups (base infrastructure)

#### 2. Database Stack
- RDS PostgreSQL instance
- DB subnet group
- DB parameter group
- DB security group
- Secrets Manager secret for credentials
- CloudWatch alarms for RDS

#### 3. Container Stack
- ECR repositories
- ECS cluster
- Task definitions (app and migrations)
- ECS service
- CloudWatch log groups
- IAM roles (execution and task roles)

#### 4. Load Balancer Stack
- Application Load Balancer
- Target groups (blue/green)
- Listeners and rules
- ALB security group
- ACM certificate (if managing via CDK)

#### 5. Deployment Stack
- CodePipeline
- CodeBuild projects
- CodeDeploy application and deployment group
- Lambda function for migration hook
- IAM roles for pipeline services

#### 6. Monitoring Stack
- CloudWatch dashboards
- CloudWatch alarms
- SNS topics for notifications
- EventBridge rules (if needed)

#### 7. DNS Stack (Optional)
- Route 53 hosted zone
- DNS records
- ACM certificate request/validation

### Cross-Stack References
- Use CDK exports/imports for cross-stack dependencies
- Network stack exports VPC ID, subnet IDs, security group IDs
- Database stack exports RDS endpoint, secret ARN
- Container stack imports network and database outputs
- Load balancer stack imports network and container outputs

### Environment Configuration
- Use CDK context or environment variables for:
  - Environment name (dev, staging, prod)
  - Domain names
  - Resource sizing parameters
  - Feature flags
- Separate parameter files for each environment

---

## 12. Implementation Phases

### Phase 1: Core Infrastructure (Week 1)
1. Set up CDK project structure
2. Implement Network Stack
3. Implement Database Stack
4. Test connectivity and basic functionality

### Phase 2: Application Deployment (Week 2)
1. Implement Container Stack
2. Implement Load Balancer Stack
3. Deploy application manually (without pipeline)
4. Verify application functionality end-to-end
5. Set up DNS and SSL certificates

### Phase 3: CI/CD Pipeline (Week 3)
1. Implement Deployment Stack
2. Create CodeBuild buildspec files
3. Implement migration Lambda function
4. Test blue/green deployments
5. Test rollback scenarios

### Phase 4: Monitoring and Optimization (Week 4)
1. Implement Monitoring Stack
2. Create CloudWatch dashboards
3. Set up alarms and notifications
4. Implement auto-scaling policies
5. Performance testing and tuning

### Phase 5: Security Hardening (Ongoing)
1. Enable WAF
2. Configure Security Hub
3. Enable GuardDuty
4. Security audit and penetration testing
5. Document security controls

### Phase 6: Documentation and Runbooks (Ongoing)
1. Architecture documentation
2. Deployment runbooks
3. Incident response procedures
4. Disaster recovery procedures
5. Cost optimization review

---

## 13. Compliance and Best Practices

### AWS Well-Architected Framework
The infrastructure design follows all six pillars:

1. **Operational Excellence**:
   - Infrastructure as Code (CDK)
   - CI/CD automation
   - Comprehensive monitoring
   - Centralized logging

2. **Security**:
   - Defense in depth (multiple security layers)
   - Encryption at rest and in transit
   - Least privilege IAM policies
   - Network isolation with security groups and private subnets

3. **Reliability**:
   - Multi-AZ deployment
   - Auto-scaling
   - Automated backups
   - Health checks and automatic recovery

4. **Performance Efficiency**:
   - Right-sized resources
   - Auto-scaling based on demand
   - CloudWatch monitoring for optimization
   - Fargate for serverless compute

5. **Cost Optimization**:
   - Fargate Spot for cost savings
   - Auto-scaling to match demand
   - Right-sizing based on metrics
   - Reserved capacity for stable workloads

6. **Sustainability**:
   - Fargate for efficient resource utilization
   - Auto-scaling to minimize waste
   - Graviton-based instances (t4g, r6g) for better energy efficiency

### Additional Best Practices
- **Tagging Strategy**: Consistent tags for cost allocation and resource
  management
- **Change Management**: All infrastructure changes via CDK (no manual changes)
- **Documentation**: Maintain up-to-date architecture diagrams and runbooks
- **Regular Reviews**: Quarterly reviews of security, cost, and performance
- **Testing**: Automated testing of infrastructure code where possible

---

## 14. Open Questions and Decisions Needed

Before implementation, the following should be determined:

1. **Domain and DNS**: Do you have a domain? Should CDK manage Route 53?
2. **SSL Certificate**: Existing certificate or create new via ACM?
3. **Monitoring Notifications**: Email addresses or integration with
   Slack/PagerDuty?
4. **Database Instance Size**: Expected load to determine appropriate instance
   class?
5. **Multi-Region**: Is multi-region DR required or single region sufficient?
6. **Budget**: Monthly budget constraints for cost optimization decisions?
7. **Compliance**: Any specific compliance requirements (HIPAA, SOC2, etc.)?
8. **CDK Language**: TypeScript or Python preference?
9. **Existing AWS Account**: New account or existing? Organization structure?
10. **Static Assets**: Any static files to serve via CloudFront/S3?

---

## Summary

This infrastructure plan provides a production-ready, scalable, secure, and
cost-effective AWS architecture for the OrgCat dotnet core 8 web application.
The design follows AWS best practices and the Well-Architected Framework,
ensuring operational excellence, security, reliability, performance efficiency,
cost optimization, and sustainability.

The phased implementation approach allows for iterative development and testing,
with clear milestones. The use of AWS CDK ensures infrastructure is
version-controlled, repeatable, and maintainable.

The database migration strategy is integrated into the deployment process,
ensuring migrations run before new application code is deployed, preventing
compatibility issues.

Once the open questions are answered, CDK implementation can begin following the
proposed stack structure and implementation phases.

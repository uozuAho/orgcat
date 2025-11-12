# AWS Infrastructure Plan for OrgCat Web Application

Made with raw claude, sonnet 4.5, no plugins.

# My summary + review
Standard, boring, guess that's fine? Not super detailed, lots of repetition.

- network
    - Multi-AZ VPC spanning at least 3 Availability Zones
        - enable VPC flow logs
    - subnets
        - public: LB + nat gateway
        - private: ECS
        - isolated: RDS
    - AWS WAF on ALB to protect against common exploits
    - AWS Shield Standard (automatic) for DDoS protection
- compute
    - ECS fargate
    - rolling deployment with circuit breaker
- database
    - RDS latestt
    - multi az with auto failover
    - Enhanced monitoring, perf insights
- deployment
    - codepipeline or step functions to do deployment

## Overview
This plan outlines a production-ready AWS infrastructure for a .NET Core 8 web
application with Razor Pages and PostgreSQL database, using AWS CDK for
infrastructure as code. The architecture follows AWS best practices for high
availability, security, monitoring, and operational excellence.

## Architecture Components

### 1. Network Infrastructure (VPC)

**VPC Design:**
- Multi-AZ VPC spanning at least 3 Availability Zones
- CIDR: /16 network (e.g., 10.0.0.0/16)
- Subnets:
  - **Public Subnets** (3): For load balancers and NAT gateways (/24 each)
  - **Private Subnets** (3): For ECS tasks (/22 each)
  - **Isolated Subnets** (3): For RDS database (/24 each)

**Network Components:**
- Internet Gateway for public internet access
- NAT Gateways in each AZ (for high availability)
- VPC Flow Logs enabled (stored in CloudWatch or S3)

### 2. Compute Layer (ECS Fargate)

**ECS Cluster:**
- AWS Fargate launch type (serverless, no EC2 management)
- Auto-scaling enabled based on CPU/memory and custom metrics

**ECS Service Configuration:**
- Multiple tasks running across AZs (minimum 2 for HA)
- Health checks configured to match app healthcheck endpoint
- Rolling deployment strategy with circuit breaker
- Deployment configuration:
  - Minimum healthy percent: 100%
  - Maximum percent: 200%
  - Ensures zero-downtime deployments

**Task Definition:**
- Container from app server Dockerfile
- Resource allocation (CPU/Memory based on app requirements)
- CloudWatch Logs integration
- Secrets management via AWS Secrets Manager
- Task execution role and task role with least-privilege permissions

### 3. Database Layer (RDS PostgreSQL)

**RDS Configuration:**
- Multi-AZ deployment for automatic failover
- PostgreSQL latest stable version
- Isolated subnets (no direct internet access)
- Security group restricting access to ECS tasks only
- Enhanced monitoring enabled
- Performance Insights enabled

**Backup Strategy:**
- Automated daily backups with 7-day retention (configurable)
- Backup window during low-traffic hours
- Transaction logs backed up every 5 minutes
- Point-in-time recovery enabled
- Cross-region backup replication for disaster recovery (optional)

**Database Security:**
- Encryption at rest using AWS KMS
- Encryption in transit (SSL/TLS required)
- Master credentials stored in AWS Secrets Manager
- Automatic credential rotation enabled
- Parameter groups with security hardening

### 4. Load Balancing (Application Load Balancer)

**ALB Configuration:**
- Internet-facing ALB in public subnets
- Cross-zone load balancing enabled
- Security group allowing HTTPS (443) and HTTP (80)
- Access logs enabled (stored in S3)

**Target Groups:**
- Health check configuration matching app endpoint
- Deregistration delay optimized for graceful shutdown
- Stickiness disabled (stateless application)

**Listeners:**
- HTTPS listener (port 443) with ACM certificate
- HTTP listener (port 80) redirecting to HTTPS
- Security policies using modern TLS (TLSv1.2+)

### 5. DNS and SSL/TLS (Route 53 + ACM)

**Route 53:**
- Hosted zone for domain management
- A/AAAA records pointing to ALB
- Health checks for monitoring
- Alias records for optimal routing

**AWS Certificate Manager:**
- SSL/TLS certificate for HTTPS
- Automatic renewal
- Certificate validation via DNS

### 6. Database Migration Workflow

**Pre-Deployment Migration Strategy:**
- AWS CodePipeline or Step Functions to orchestrate deployment
- ECS Task for migration container (runs once)
- Migration workflow:
  1. Pull new migration container image
  2. Run migration ECS task
  3. Wait for task completion and check exit code
  4. If successful, proceed to deploy new app version
  5. If failed, halt deployment and alert

**Migration Task Configuration:**
- Same VPC and security groups as app (database access)
- CloudWatch Logs for migration output
- Timeout configured appropriately
- Failure handling with SNS notifications

### 7. Container Registry (ECR)

**ECR Repositories:**
- Private repository for app server image
- Private repository for migration image
- Image scanning enabled (scan on push)
- Lifecycle policies to clean up old images
- Cross-region replication for disaster recovery (optional)

**Security:**
- IAM-based access control
- Image immutability enabled
- Encryption at rest

### 8. Secrets Management (AWS Secrets Manager)

**Secrets Stored:**
- Database master password
- Database connection string
- Application secrets/keys
- Third-party API keys (if any)

**Configuration:**
- Automatic rotation for database credentials
- Fine-grained IAM permissions for ECS tasks
- Encryption using KMS
- Version management for rollback capability

### 9. Monitoring and Logging

**CloudWatch Monitoring:**
- Container-level logs from ECS tasks
- Application logs streamed to CloudWatch Logs
- Log retention policies (e.g., 30 days)
- Log groups for:
  - Application logs
  - Migration logs
  - VPC Flow Logs
  - ALB Access Logs

**Metrics and Alarms:**
- ECS service metrics (CPU, memory, task count)
- ALB metrics (request count, latency, error rates)
- RDS metrics (CPU, connections, storage, replication lag)
- Custom application metrics via CloudWatch agent
- Alarms for critical thresholds with SNS notifications

**CloudWatch Dashboards:**
- Unified view of application health
- Key performance indicators
- Database performance metrics

**AWS X-Ray (Optional):**
- Distributed tracing for request analysis
- Performance bottleneck identification

### 10. Security

**IAM Roles and Policies:**
- Task execution role: Pull images, retrieve secrets, write logs
- Task role: Application-specific permissions (least privilege)
- CodeBuild/CodePipeline roles for CI/CD
- Separate roles for different environments

**Security Groups:**
- ALB security group: Allow 80/443 from internet
- ECS security group: Allow traffic only from ALB
- RDS security group: Allow PostgreSQL port only from ECS
- Egress rules restricted to necessary destinations

**Network Security:**
- NACLs for additional layer of defense (optional)
- VPC Flow Logs for traffic analysis
- AWS WAF on ALB to protect against common exploits
- AWS Shield Standard (automatic) for DDoS protection

**Compliance and Governance:**
- AWS Config for resource compliance tracking
- CloudTrail for API audit logging
- AWS Systems Manager for parameter management
- GuardDuty for threat detection (optional)

### 11. Auto-Scaling

**ECS Service Auto-Scaling:**
- Target Tracking Scaling:
  - CPU utilization target (e.g., 70%)
  - Memory utilization target (e.g., 80%)
  - ALB request count per target
- Scheduled scaling for predictable traffic patterns
- Scale-out faster than scale-in for performance

**Database Auto-Scaling:**
- RDS storage auto-scaling enabled
- Read replicas for read-heavy workloads (if needed)

### 12. CI/CD Pipeline (Deployment)

**AWS CodePipeline Stages:**
1. **Source Stage**: GitHub/CodeCommit trigger on push
2. **Build Stage**: CodeBuild
   - Build Docker images for app and migrations
   - Run tests
   - Push images to ECR with version tags
3. **Pre-Deploy Stage**: Run database migrations
   - Launch migration ECS task
   - Wait for completion
   - Check exit status
4. **Deploy Stage**: Update ECS service
   - New task definition with new image
   - Rolling deployment with health checks
   - Automatic rollback on failure

**CodeBuild Configuration:**
- Build spec for Docker builds
- Unit and integration tests
- Security scanning of Docker images
- Environment variables from Secrets Manager

### 13. Disaster Recovery and Backup

**RDS Backup Strategy:**
- Automated daily snapshots (7-day retention minimum)
- Manual snapshots before major changes
- Cross-region snapshot replication
- Point-in-time recovery window
- RPO: < 5 minutes, RTO: < 30 minutes

**Application Layer:**
- Immutable infrastructure (redeploy from ECR)
- Infrastructure as Code in version control
- Multi-region deployment capability (optional)

**Recovery Procedures:**
- Documented runbooks for common failure scenarios
- Disaster recovery testing schedule

### 14. Cost Optimization

**Strategies:**
- Fargate Spot for non-production environments
- RDS Reserved Instances for production (1 or 3 year)
- S3 lifecycle policies for log archival
- CloudWatch log retention policies
- Right-sizing of ECS tasks and RDS instances
- Use of AWS Cost Explorer and Budgets
- Tagging strategy for cost allocation

### 15. Environment Strategy

**Environments:**
- **Production**: Full HA setup as described above
- **Staging**: Similar to prod, possibly single-AZ to save costs
- **Development**: Minimal setup, potentially single task, smaller RDS

**Infrastructure Separation:**
- Separate AWS accounts per environment (recommended)
- Or separate VPCs with strict IAM boundaries
- Separate ECR repositories or image tags per environment

### 16. Observability and Troubleshooting

**Centralized Logging:**
- All logs aggregated in CloudWatch Logs
- Log Insights for querying and analysis
- Exportable to S3 for long-term retention

**Debugging Tools:**
- ECS Exec enabled for container access (emergencies)
- CloudWatch Container Insights for enhanced metrics
- VPC Reachability Analyzer for network troubleshooting

## Implementation Phases

### Phase 1: Core Infrastructure
- VPC and networking
- Security groups and IAM roles
- ECR repositories
- Secrets Manager setup

### Phase 2: Database
- RDS PostgreSQL instance
- Parameter groups and security
- Backup configuration
- Secrets storage

### Phase 3: Compute and Load Balancing
- ECS cluster and task definitions
- Application Load Balancer
- Target groups and health checks
- Security group rules

### Phase 4: DNS and SSL
- Route 53 hosted zone
- ACM certificate
- DNS records

### Phase 5: Migration Workflow
- Migration task definition
- CodePipeline or Step Functions orchestration
- Testing migration process

### Phase 6: CI/CD Pipeline
- CodePipeline setup
- CodeBuild configuration
- Automated deployments
- Rollback procedures

### Phase 7: Monitoring and Alarms
- CloudWatch dashboards
- Alarms and SNS topics
- Log aggregation and retention

### Phase 8: Security Hardening
- AWS WAF rules
- GuardDuty enablement
- Security audit with AWS Config
- Penetration testing

## CDK Stack Structure

When implementing with AWS CDK, recommend the following stack organization:

1. **NetworkStack**: VPC, subnets, NAT gateways, security groups
2. **DatabaseStack**: RDS, parameter groups, secrets (depends on NetworkStack)
3. **ComputeStack**: ECS cluster, task definitions, services (depends on
   NetworkStack, DatabaseStack)
4. **LoadBalancerStack**: ALB, target groups, listeners (depends on
   ComputeStack)
5. **DnsStack**: Route 53, ACM certificates (depends on LoadBalancerStack)
6. **PipelineStack**: CodePipeline, CodeBuild, ECR
7. **MonitoringStack**: CloudWatch dashboards, alarms, SNS topics

## Key Considerations

1. **Database Migrations**: Critical to run before new app version deploys.
   Consider using AWS Step Functions for complex orchestration with error
   handling.

2. **Zero-Downtime Deployments**: ECS rolling deployments with health checks
   ensure new containers are healthy before old ones are terminated.

3. **Secrets Rotation**: Implement automatic rotation for database credentials.
   Ensure application handles connection resets gracefully.

4. **Monitoring**: Set up comprehensive monitoring from day one. Include custom
   application metrics.

5. **Cost Management**: Start with monitoring and alerts. Right-size resources
   after observing real-world usage patterns.

6. **Security**: Follow least-privilege principle. Regular security audits. Keep
   dependencies updated.

7. **Documentation**: Maintain runbooks for common operations (deployments,
   rollbacks, scaling, incident response).

## Success Metrics

- **Availability**: 99.9% uptime target
- **Performance**: Response time < 500ms for 95th percentile
- **Recovery**: RTO < 30 minutes, RPO < 5 minutes
- **Deployment Frequency**: Multiple times per day capability
- **Change Failure Rate**: < 5%
- **Mean Time to Recovery**: < 1 hour

## Next Steps

After plan approval:
1. Set up AWS account structure (if using multiple accounts)
2. Initialize CDK project with TypeScript or Python
3. Implement stacks in phases as outlined above
4. Test in development environment
5. Implement CI/CD pipeline
6. Stage environment deployment and testing
7. Production deployment with careful monitoring
8. Post-deployment optimization and tuning

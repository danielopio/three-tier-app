# Three-tier app on AWS

A production-style three-tier application built with Terraform: a custom VPC, an application load balancer, a Dockerized app on ECS Fargate, and RDS in a private subnet. Orders run through an event pipeline (SQS, EventBridge, Step Functions) with retries and a dead-letter queue. A CloudWatch dashboard and alarms watch the whole thing.

This is the second of three portfolio projects. The first, a serverless SaaS API, is at github.com/danielopio/serverless-saas-api.

## Architecture so far (Day 1: the network foundation)

- One VPC, 10.0.0.0/16, in us-east-2, with DNS support and DNS hostnames on (ECS and RDS need them later this week)
- Two public subnets, 10.0.1.0/24 and 10.0.2.0/24, across us-east-2a and us-east-2b, for the load balancer
- Two private subnets, 10.0.11.0/24 and 10.0.12.0/24, for the app tasks and the database. No public IPs, and no route to the internet gateway
- One internet gateway on the public side
- One NAT gateway in the first public subnet, so private resources can reach out (pull container images, call AWS APIs) without being reached
- The network is a reusable Terraform module. The root module passes in the CIDRs and availability zones; nothing account-specific is hard-coded inside the module

The shape, in plain text:

internet, then the internet gateway, then the public subnets (the load balancer lands here on Day 2). The NAT gateway sits in a public subnet, and behind it the private subnets (ECS tasks on Day 2, RDS on Day 3).

## A deliberate cost call

Production would run one NAT gateway per availability zone. A NAT gateway costs about $32 a month, so this build runs one and says so. If the zone hosting it fails, private resources in the other zone lose outbound access until it is fixed. That tradeoff is fine for a portfolio build. It would be wrong for a system carrying real traffic.

## What is next

- Day 2: the Dockerized app on ECS Fargate, behind an ALB in the public subnets
- Day 3: RDS in the private subnets
- Day 4: the event pipeline (SQS, EventBridge, Step Functions) and CloudWatch monitoring
- CI/CD with GitHub Actions and OIDC, the same pattern as Project 1

## What broke and how I fixed it

Nothing yet. Day 1 went clean: init, plan (14 resources), apply, and the CLI checks matched the design exactly, including the deliberate check that the private route table points at the NAT gateway and has no internet gateway route. Real entries land here as they happen.

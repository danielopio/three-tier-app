# Three-tier app on AWS

A production-style three-tier application built with Terraform: a custom VPC, an application load balancer, a Dockerized app on ECS Fargate, and RDS in a private subnet. Orders run through an event pipeline (SQS, EventBridge, Step Functions) with retries and a dead-letter queue. A CloudWatch dashboard and alarms watch the whole thing.

This is the second of three portfolio projects. The first, a serverless SaaS API, is at github.com/danielopio/serverless-saas-api.

Live app: http://three-tier-app-alb-681972780.us-east-2.elb.amazonaws.com (the /health route returns a small JSON ok)

## Architecture so far

Day 1, the network:

- One VPC, 10.0.0.0/16, in us-east-2, with DNS support and DNS hostnames on
- Two public subnets, 10.0.1.0/24 and 10.0.2.0/24, across us-east-2a and us-east-2b, for the load balancer
- Two private subnets, 10.0.11.0/24 and 10.0.12.0/24, for the app tasks and the database. No public IPs, and no route to the internet gateway
- One internet gateway on the public side
- One NAT gateway in the first public subnet, so private resources can reach out (pull container images, call AWS APIs) without being reached
- The network is a reusable Terraform module. The root module passes in the CIDRs and availability zones; nothing account-specific is hard-coded inside the module

Day 2, the app tier:

- A small Flask app with two routes, / and /health, in a Docker image based on python:3.12-slim. Dependencies are pinned, and the app runs as a non-root user under gunicorn, a production server
- The image lives in ECR, with scanning on push and immutable tags. Today's image is tagged v1
- An ECS Fargate service with a desired count of 2, one task in each private subnet, and no public IPs assigned. The tasks reach ECR and CloudWatch through the NAT gateway from Day 1, which is that design paying off
- The tasks run on ARM64 (Graviton). The build laptop is ARM-based, so the image is ARM. Matching the task architecture to the image is deliberate, and Graviton costs less per task
- An application load balancer in the public subnets is the only way in: a listener on port 80, and a target group that health-checks /health every 30 seconds
- Security groups are chained, and no wider than that: the load balancer takes port 80 from the internet, and the tasks take port 8080 only from the load balancer's security group. No rule reaches a task directly, and there is no SSH anywhere, because Fargate has none to open
- Two IAM roles, kept separate the way ECS expects: an execution role that pulls the image and writes logs, and a task role for the app itself. The task role has no permissions at all today, on purpose. The app needs nothing yet
- Logs go to a CloudWatch log group, /ecs/three-tier-app, kept for 7 days

## A deliberate cost call

Production would run one NAT gateway per availability zone. A NAT gateway costs about $32 a month, so this build runs one and says so. If the zone hosting it fails, private resources in the other zone lose outbound access until it is fixed. That tradeoff is fine for a portfolio build. It would be wrong for a system carrying real traffic.

## What is next

- Day 3: RDS in the private subnets, wired to the app
- Day 4: the event pipeline (SQS, EventBridge, Step Functions) and CloudWatch monitoring
- CI/CD with GitHub Actions and OIDC, the same pattern as Project 1. Today the image push and the apply were manual on purpose: the manual path works first, then it gets automated

## What broke and how I fixed it

Day 1 went clean: init, plan, apply, and the CLI checks matched the design exactly. Day 2 did not:

1. Docker Desktop would not start. The Virtual Machine Platform Windows feature was off, and Docker said so on its own screen. I ran wsl --install in an administrator PowerShell and restarted Windows. The engine still sat on "Starting the Docker Engine" and answered API calls with a 500 until I quit Docker Desktop, ran wsl --shutdown, and started it again. On Windows, Docker problems are usually WSL problems.

2. The first ECR login failed with a 400 error. Piping aws ecr get-login-password straight into docker login in PowerShell mangles the password on the way through. Capturing the password in a variable first, then passing it to docker login, worked immediately. The push after the failed login failed too, for the obvious reason: no credentials.

3. A targeted Terraform apply failed with Invalid target "module". PowerShell split the unquoted -target value at the first dot, so Terraform received only the word module. Quoting the target fixed it.

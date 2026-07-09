# AWS CI/CD Practice Project

Minimal Node.js app + config to practice:
Source (GitHub) → Build → Test → Deploy to Dev → Manual Approval → Deploy to Prod

## 1. Project structure
```
aws-cicd-demo/
├── src/index.js              # Express app (routes: / and /health)
├── src/index.test.js         # Jest + Supertest tests
├── package.json
├── .env.development
├── .env.production
├── Dockerfile                 # ARG NODE_ENV switches env + entry
├── buildspec-build.yml        # CodeBuild: install, build+push dev image
├── buildspec-test.yml         # CodeBuild: run tests inside dev image
├── buildspec-promote.yml      # CodeBuild: re-tag dev image as prod (post-approval)
├── appspec-dev.yml            # CodeDeploy spec for dev deployment group
├── appspec-prod.yml           # CodeDeploy spec for prod deployment group
└── scripts/                   # CodeDeploy lifecycle hooks
```

## 2. One-time AWS setup

1. **ECR**: `aws ecr create-repository --repository-name aws-cicd-demo`
2. **GitHub → CodeCommit substitute**: push this folder to a GitHub repo, then create a
   **CodeStar Connection** (Developer Tools → Settings → Connections) authorizing AWS to
   read that repo. Use this connection as the pipeline's Source action instead of CodeCommit.
3. **One EC2 instance** hosting both environments side by side (dev on port 3000, prod on port 8080):
   - Tag it `App=aws-cicd-demo` (this single tag is used by *both* deployment groups below).
   - Install the CodeDeploy agent (`https://docs.aws.amazon.com/codedeploy/latest/userguide/codedeploy-agent-operations-install.html`).
   - Attach an IAM instance profile allowing `ecr:GetAuthorizationToken`, `ecr:BatchGetImage`, `ecr:GetDownloadUrlForLayer`.
   - Open both port 3000 and port 8080 in its security group.
4. **CodeDeploy application**: `aws-cicd-demo`
   - Deployment group `dev` → EC2 tag `App=aws-cicd-demo`, in-place deployment.
   - Deployment group `prod` → **same** EC2 tag `App=aws-cicd-demo`, in-place deployment.
   - Both groups point at the same instance on purpose — they just start/stop *different named containers* on it (`app-dev` on :3000, `app-prod` on :8080), so a dev deploy never touches the prod container and vice versa.
5. **CodeBuild projects** (all use a Docker-enabled build image, e.g. `aws/codebuild/amazonlinux2-x86_64-standard:5.0`, with **privileged mode ON** for Docker builds):
   - `demo-build` → buildspec-build.yml
   - `demo-test` → buildspec-test.yml
   - `demo-promote` → buildspec-promote.yml
   - Each needs an env variable `AWS_ACCOUNT_ID` and an IAM role with ECR push/pull permissions.

## 3. CodePipeline stages

| Stage | Action | Provider |
|---|---|---|
| Source | Pull from GitHub | CodeStar Connection |
| Build | Run `buildspec-build.yml` (build + push `:dev` image) | CodeBuild (`demo-build`) |
| Test | Run `buildspec-test.yml` (`docker run ... npm test`) | CodeBuild (`demo-test`) |
| Deploy to Dev | Deploy `:dev` image via `appspec-dev.yml` | CodeDeploy (group `dev`) |
| Manual Approval | Reviewer approves/rejects | Manual approval action |
| Promote | Run `buildspec-promote.yml` (tag `:dev` → `:prod`, push) | CodeBuild (`demo-promote`) |
| Deploy to Prod | Deploy `:prod` image via `appspec-prod.yml` | CodeDeploy (group `prod`) |

This matches: **source → build → test → deploy to dev → manual review → deploy to prod**
(the "Promote" step is a small implementation detail — it just re-tags the exact image
that already passed tests as `prod`, so prod always runs what was validated in dev).

Quick CLI skeleton (fill in ARNs/role names) if you'd rather script it than use the console:
```bash
aws codepipeline create-pipeline --cli-input-json file://pipeline.json
```
(Generate `pipeline.json` via `aws codepipeline get-pipeline` from a pipeline you first
click together in the console once — much faster than hand-writing the JSON for this practice project.)

## 4. Local testing (before touching AWS)
```bash
npm install
npm test                        # runs Jest suite
NODE_ENV=development npm run dev

# Docker
docker build --build-arg NODE_ENV=development -t aws-cicd-demo:dev .
docker run --rm -p 3000:3000 aws-cicd-demo:dev
curl localhost:3000/health
```

## 5. Single-instance layout

Both environments live on the same box, kept apart by container name + port:

| | Container name | Port | Image tag |
|---|---|---|---|
| Dev | `app-dev` | 3000 | `:dev` |
| Prod | `app-prod` | 8080 | `:prod` |

`scripts/stop_dev.sh` / `start_dev.sh` only ever touch `app-dev`, and the prod scripts only
ever touch `app-prod` — so deploying to dev can't accidentally kill the prod container, even
though they're on the same machine. Both appspec files write source files to the same
`/home/ec2-user/app` path on that instance, which is harmless since it's the same repo either way.

## 6. Notes / things to edit before real use
- Replace `<your_aws_account_id>` in `scripts/start_dev.sh` and `scripts/start_prod.sh`.
- Region is hardcoded to `us-east-1` — change everywhere if needed.
- This uses EC2 + CodeDeploy (simplest to learn on). If you'd rather learn ECS/Fargate
  deployments instead, say so and the appspec/buildspec files change shape (task
  definition + `CodeDeployDefault.ECSAllAtOnce` instead of EC2 hooks).
- Using one instance for both dev and prod is fine for learning, but in a real setup you'd
  want them isolated (a bad prod deploy shouldn't be able to exhaust the CPU/memory dev also
  needs, and a security incident in one shouldn't reach the other).

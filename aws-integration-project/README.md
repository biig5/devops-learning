# AWS Services Integration Project

A small but complete AWS setup built by hand with the AWS CLI: a custom network, a web app running in Docker on EC2, its content stored on an EBS volume, and automatic backups to a private S3 bucket. The instance reaches S3 through an IAM role with least-privilege permissions, so no access keys are ever stored on the server.

Built as the integration project for Module 6 (Cloud Computing with AWS) of my DevOps learning path.

## Architecture

```
Internet
   |
[Internet Gateway]
   |
[Route table: 0.0.0.0/0 -> IGW]
   |
[Public subnet 10.0.1.0/24]  (inside custom VPC 10.0.0.0/16, eu-north-1b)
   |
[EC2 t3.micro, Ubuntu 24.04]  <-- Security group: SSH + HTTP from my IP only
   |-- Docker container (biig5/devops-demo, nginx) serving /data/site
   |-- EBS volume (1 GiB gp3, ext4) mounted at /data
   |-- IAM role via instance profile
   |
   v
[S3 bucket: private, public access blocked]  <-- backups/ (tar.gz archives)
```

## What I built

| Piece | Details |
|---|---|
| Network | Custom VPC, one public subnet, internet gateway, route table with a default route |
| Firewall | Security group allowing ports 22 and 80 from my own IP only (`/32`) |
| Compute | EC2 t3.micro (Ubuntu 24.04), Docker and AWS CLI installed on first boot through user data |
| App | `biig5/devops-demo` (nginx), built and pushed to Docker Hub by my GitHub Actions pipeline |
| Storage | 1 GiB gp3 EBS volume, formatted ext4, mounted at `/data`; the page lives in `/data/site` and is bind-mounted into the container |
| Backups | `backup-to-s3.sh` archives `/data/site` with a timestamp and uploads it to S3 |
| Security | IAM role and instance profile with `s3:PutObject`, `s3:GetObject` and `s3:ListBucket` on one bucket only; bucket has all public access blocked |

## Files

- `userdata.sh`: first-boot script that installs Docker and the AWS CLI
- `trust.json`: IAM trust policy (lets EC2 assume the role)
- `s3-policy.json`: least-privilege permission policy for the backup bucket
- `backup-to-s3.sh`: backup script (bucket name as argument, error checks, cleans up its temp file)

## How it was built (outline)

Resource IDs differ on every run; the variables below stand for the values the commands returned.

1. **Network:** `create-vpc`, `create-subnet`, `create-internet-gateway`, `attach-internet-gateway`, `create-route-table`, `create-route`, `associate-route-table`
2. **Security group and bucket:** `create-security-group`, `authorize-security-group-ingress` (my IP only), `s3api create-bucket`, `s3api put-public-access-block`
3. **IAM:** `create-role` with `trust.json`, `put-role-policy` with `s3-policy.json`, `create-instance-profile`, `add-role-to-instance-profile`
4. **Instance:** `run-instances` with the subnet, security group, instance profile and `userdata.sh`
5. **Volume:** `create-volume` in the same availability zone, `attach-volume`; on the instance: `mkfs -t ext4`, `mount /dev/nvme1n1 /data`
6. **App:** `docker run -d -p 80:80 --name devops-demo -v /data/site:/usr/share/nginx/html biig5/devops-demo`
7. **Backup:** `./backup-to-s3.sh <bucket-name>`

## Verification

- The page loaded in the browser from the instance's public IP and showed content stored on the EBS volume.
- The backup script uploaded a `.tar.gz` archive to `s3://<bucket>/backups/`.
- **Restore test:** downloaded the archive, listed it with `tar -tzf`, and read `site/index.html` back out of it.
- **Least privilege test:** `aws s3 rm` from the instance returned `AccessDenied` because the role has no `s3:DeleteObject` permission. The instance can write and read backups, but cannot delete them.
- `aws sts get-caller-identity` on the instance showed the assumed role, which confirms authentication came from the instance profile and not from stored keys.

## Cleanup

Everything was deleted at the end, in dependency order: instance, volume, bucket (with its objects), instance profile and role, security group, route table, internet gateway, subnet, VPC, key pair. A final listing confirmed that only the default VPC remained.

## What I learned

- Why order matters in AWS: a route table can't be deleted while it is associated, an internet gateway must be detached before deletion, a volume must be in the same availability zone as the instance.
- How an IAM role, a trust policy, a permission policy and an instance profile fit together, and why a role is safer than access keys on a server.
- The difference between a disk the instance sees (`nvme1n1`) and the name AWS uses (`/dev/sdf`), and that formatting a disk twice erases it.
- A backup only counts after a restore test.

## Possible improvements

This is a learning project, not a production design. Next steps I would take:

- Add the volume to `/etc/fstab` so the mount survives a reboot
- Run the backup on a schedule with cron
- Turn on S3 versioning and a lifecycle rule for old backups
- Rebuild the whole setup with Terraform
- Use a private subnet with a load balancer, AWS Systems Manager instead of SSH, and HTTPS

## Tools

AWS CLI, EC2, EBS, S3, IAM, VPC, Docker, Bash
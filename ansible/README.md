# Install Nginx

This is the legacy SSH-based installation draft. For the current SSM and Docker
deployment and the monitoring playbook, follow the [project README](../README.md).
The current Terraform security groups do not allow SSH, and the Docker app uses
the same port as this standalone Nginx service.

This playbook installs Ubuntu's Nginx package, validates its configuration,
enables it at boot, starts it, and checks HTTP locally on the web server.
It keeps the packaged default site and is safe to run repeatedly.

## Prerequisites

- Apply `terraform/` first.
- Run Ansible from the controller (`10.0.0.135`), or another machine with a
  route into the VPC. The inventory targets the web server's private IP
  `10.0.0.5`; the existing security group only permits SSH from the VPC.
- Install `ansible-core` 2.16 or later and an SSH client on the controller.
  Controller setup is separate from this playbook. Its current security group
  allows outbound HTTPS and VPC SSH, but not HTTP; use HTTPS package sources
  or separately allow the egress required to install controller tools.
- Make the private key for the EC2 key pair `pulek-key` available securely on
  the controller (outside this repository), or load it into an SSH agent.
  Session Manager access to the controller does not authenticate SSH to the
  web server.
- The web server needs outbound access to Ubuntu package repositories.
  The playbook uses Ubuntu's `ubuntu` user and passwordless `sudo`.

## Run

Copy this directory to the controller, then run from inside it so Ansible
loads `ansible.cfg`:

```sh
cd ansible
chmod 600 ~/.ssh/pulek-key.pem

# On first connection, verify the host-key fingerprint through a trusted
# channel before accepting it. Host-key checking remains enabled.
ssh -i ~/.ssh/pulek-key.pem ubuntu@10.0.0.5
# Exit the SSH session before running the following commands.

ansible-playbook install-nginx.yml --syntax-check
ansible webservers -m ansible.builtin.ping --private-key ~/.ssh/pulek-key.pem
ansible-playbook install-nginx.yml --private-key ~/.ssh/pulek-key.pem
```

Replace the example key path with your own. With a loaded SSH-agent key, omit
`--private-key`. Do not commit private keys.

For a dry run, add `--check --diff`. On a fresh server, service checks may fail
in check mode because the simulated package installation does not create the
Nginx service.

After a successful run, open `http://<web_server_public_ip>` using the
`web_server_public_ip` Terraform output. The existing security group permits
public HTTP on port 80.

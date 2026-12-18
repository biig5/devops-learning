#!/bin/bash
apt-get update
apt-get install -y docker.io unzip
snap install aws-cli --classic
usermod -aG docker ubuntu

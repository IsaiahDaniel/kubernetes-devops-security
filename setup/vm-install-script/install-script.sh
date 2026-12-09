#!/bin/bash
set -eo pipefail

echo ".........----------------#################._.-.-BASE SETUP & CONTAINERD-.-._.#################----------------........."
rm -f /etc/apt/sources.list.d/kubernetes.list
apt-get update
apt-get install -y apt-transport-https ca-certificates curl gpg vim build-essential jq python3-pip containerd

# Configure containerd with systemd cgroup driver
mkdir -p /etc/containerd
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
systemctl restart containerd
systemctl enable containerd

# Kernel modules & sysctl required for Kubernetes networking
cat <<EOF > /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

cat <<EOF > /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF
sysctl --system

# Disable swap (required by kubelet)
swapoff -a
sed -i '/ swap / s/^/#/' /etc/fstab

echo ".........----------------#################._.-.-KUBERNETES (v1.31)-.-._.#################----------------........."
KUBE_MINOR=v1.31
install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://pkgs.k8s.io/core:/stable:/${KUBE_MINOR}/deb/Release.key \
  | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/${KUBE_MINOR}/deb/ /" \
  > /etc/apt/sources.list.d/kubernetes.list

apt-get update
apt-get install -y kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl
systemctl enable --now kubelet

kubeadm reset -f || true
kubeadm init --pod-network-cidr=10.244.0.0/16 --skip-token-print

# Configure kubeconfig for both root and your login user
mkdir -p /root/.kube
cp -f /etc/kubernetes/admin.conf /root/.kube/config

if [ -n "${SUDO_USER:-}" ]; then
  USER_HOME=$(getent passwd "$SUDO_USER" | cut -d: -f6)
  mkdir -p "$USER_HOME/.kube"
  cp -f /etc/kubernetes/admin.conf "$USER_HOME/.kube/config"
  chown -R "$SUDO_USER:$SUDO_USER" "$USER_HOME/.kube"
fi

# Install Flannel CNI plugin
kubectl --kubeconfig=/etc/kubernetes/admin.conf apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

# Untaint control-plane node so workloads can schedule on this single-node VM
NODE_NAME=$(kubectl --kubeconfig=/etc/kubernetes/admin.conf get nodes -o jsonpath='{.items[0].metadata.name}')
kubectl --kubeconfig=/etc/kubernetes/admin.conf taint nodes "$NODE_NAME" node-role.kubernetes.io/control-plane:NoSchedule- || true
kubectl --kubeconfig=/etc/kubernetes/admin.conf get nodes -o wide

echo ".........----------------#################._.-.-JAVA 21 & MAVEN-.-._.#################----------------........."
curl -fsSL https://packages.adoptium.net/artifactory/api/gpg/key/public \
  | gpg --dearmor --yes -o /etc/apt/trusted.gpg.d/adoptium.gpg
. /etc/os-release
echo "deb https://packages.adoptium.net/artifactory/deb ${VERSION_CODENAME} main" \
  > /etc/apt/sources.list.d/adoptium.list

apt-get update
apt-get install -y temurin-21-jdk maven
update-java-alternatives -s temurin-21-jdk-amd64 || true
java -version
mvn -v

echo ".........----------------#################._.-.-DOCKER & JENKINS-.-._.#################----------------........."
apt-get install -y docker.io fontconfig wget
systemctl enable --now docker

curl -fsSL https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key \
  -o /etc/apt/keyrings/jenkins-keyring.asc
echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
  > /etc/apt/sources.list.d/jenkins.list

apt-get update
apt-get install -y jenkins
usermod -aG docker jenkins
systemctl enable --now jenkins
systemctl restart jenkins

echo ".........----------------#################._.-.-COMPLETED-.-._.#################----------------........."
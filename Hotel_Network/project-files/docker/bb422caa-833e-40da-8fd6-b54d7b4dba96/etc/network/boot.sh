#!/bin/bash
set -e
ip link set dev eth0 up
ip link set dev eth1 up
ip addr replace 10.0.0.2/30 dev eth0
ip addr replace 192.168.100.1/28 dev eth1

if ! grep -q '^hostname ' /etc/frr/frr.conf 2>/dev/null; then
    cat > /etc/frr/frr.conf << 'EOF'
frr defaults traditional
hostname R2
no ipv6 forwarding
!
ip route 192.168.10.0/24 10.0.0.1
ip route 192.168.20.0/26 10.0.0.1
ip route 192.168.30.0/26 10.0.0.1
ip route 192.168.40.0/26 10.0.0.1
!
end
EOF
    chown frr:frr /etc/frr/frr.conf
fi

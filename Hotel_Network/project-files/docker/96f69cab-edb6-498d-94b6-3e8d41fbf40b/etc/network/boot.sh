#!/bin/bash
set -e
ip link set dev eth0 up
ip link set dev eth1 up

for vid_cidr in "10:192.168.10.1/24" "20:192.168.20.1/26" "30:192.168.30.1/26" "40:192.168.40.1/26"; do
    vid="${vid_cidr%%:*}"
    cidr="${vid_cidr#*:}"
    if ! ip link show "eth0.${vid}" >/dev/null 2>&1; then
        ip link add link eth0 name "eth0.${vid}" type vlan id "${vid}"
    fi
    ip link set dev "eth0.${vid}" up
    ip addr replace "${cidr}" dev "eth0.${vid}"
done

ip addr replace 10.0.0.1/30 dev eth1

# Seed FRRouting config on first boot so vtysh persists changes
if ! grep -q '^hostname ' /etc/frr/frr.conf 2>/dev/null; then
    cat > /etc/frr/frr.conf << 'EOF'
frr defaults traditional
hostname R1
no ipv6 forwarding
!
ip route 192.168.100.0/28 10.0.0.2
!
end
EOF
    chown frr:frr /etc/frr/frr.conf
fi

# Start DHCP server for Guest Wi-Fi (VLAN 10)
pkill dnsmasq 2>/dev/null || true
dnsmasq     --interface=eth0.10     --bind-interfaces     --port=0     --no-resolv     --dhcp-range=192.168.10.11,192.168.10.250,255.255.255.0,8h     --dhcp-option=3,192.168.10.1     --dhcp-option=6,8.8.8.8     --dhcp-leasefile=/tmp/dnsmasq.leases

# ACL: block guests (VLAN 10) from internal subnets (same as Cisco GUEST-IN)
iptables -F FORWARD
iptables -N GUEST-IN 2>/dev/null || iptables -F GUEST-IN
iptables -A GUEST-IN -d 192.168.20.0/26 -j REJECT --reject-with icmp-admin-prohibited
iptables -A GUEST-IN -d 192.168.30.0/26 -j REJECT --reject-with icmp-admin-prohibited
iptables -A GUEST-IN -d 192.168.40.0/26 -j REJECT --reject-with icmp-admin-prohibited
iptables -A GUEST-IN -d 192.168.100.0/28 -j REJECT --reject-with icmp-admin-prohibited
iptables -A GUEST-IN -d 10.0.0.0/30 -j REJECT --reject-with icmp-admin-prohibited
iptables -A GUEST-IN -j ACCEPT
iptables -A FORWARD -i eth0.10 -s 192.168.10.0/24 -j GUEST-IN

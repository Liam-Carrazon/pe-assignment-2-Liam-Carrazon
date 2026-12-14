# Part 5 - The fault

## Symptom

DNS, DHCP and HTTPS all worked from outside before I enabled the firewall. After `ufw --force enable` with `443/tcp` allowed, HTTPS timed out from the host:

```
$ curl -v -m 5 -k --resolve www.cedar76.lab:8523:127.0.0.1 https://www.cedar76.lab:8523/
*   Trying 127.0.0.1:8523...
* Connection timed out after 5014 milliseconds
curl: (28) Connection timed out after 5014 milliseconds
```

`ufw status` still showed `443/tcp ALLOW Anywhere`, and DNS and the HTTP redirect kept working, so my own rule was not the problem.

## Cause

Lines 74-75 of `/etc/ufw/before.rules` had a rule added by the previous admin:

```
# block https until the new certificate is installed
-A ufw-before-input -p tcp --dport 443 -j DROP
```

The rule was also live in the firewall:

```
$ iptables -S ufw-before-input | grep -i drop
-A ufw-before-input -m conntrack --ctstate INVALID -j DROP
-A ufw-before-input -p tcp -m tcp --dport 443 -j DROP
```

UFW checks the `ufw-before-input` chain before `ufw-user-input`, which is where `ufw allow` puts my rules. Every packet to port 443 was dropped there and never reached my allow rule. It only appeared once UFW was enabled, because that is when before.rules gets loaded.

## Repair at the source

I made a backup, removed the comment and the DROP rule from `/etc/ufw/before.rules`, and ran `ufw reload`. I did not change my own rules or add an extra rule to override it.

```
$ diff /root/before.rules.orig /etc/ufw/before.rules
74,75d73
< # block https until the new certificate is installed
< -A ufw-before-input -p tcp --dport 443 -j DROP
```

## Proof

```
$ iptables -S ufw-before-input | grep 443
(no output)

$ curl -m 5 -k --resolve www.cedar76.lab:8523:127.0.0.1 https://www.cedar76.lab:8523/
<html><body><h1>Cedar Cycling</h1></body></html>
```

In report.txt: section 6 shows the HTTPS page from outside, section 8 shows UFW active without the 443 DROP in iptables, and section 10 shows before.rules no longer has a DROP on port 443.

## Justification and AI use

I used Claude as a guide for the commands in each part and to check how UFW orders its chains. I tested every part from outside myself, which is how the HTTPS timeout showed up after enabling UFW. I found the DROP rule in before.rules and in iptables myself, repaired it, and checked the result with curl from the host.
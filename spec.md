# Your server specification

Generated for GitHub user **liam-carrazon**. These values are yours; your
neighbour's are different. Every requirement is checked against exactly these
values, so copy them carefully.

| Setting | Your value |
|---|---|
| Company | Cedar Cycling |
| Domain | `cedar76.lab` |
| Server hostname | `srv-cedar-76` |
| Office subnet | `10.244.249.0/24` |
| Server IP address (`ns1` and `www`) | `10.244.249.28` |
| Extra name (CNAME for `www`) | `portal.cedar76.lab` |
| DHCP range | `10.244.249.100` - `10.244.249.192` |
| DHCP lease time | `7200` seconds |
| DNS port on your host | `5474` (TCP and UDP) |
| HTTP port on your host | `8120` |
| HTTPS port on your host | `8523` |
| Extra firewall rule | allow TCP `5000` only from `10.244.249.0/24` |
| Resource limit | `0.75` CPU, `256m` memory |

The container runs on its own Docker network with your office subnet, so the
server really has the address `10.244.249.28`.

> Re-running `./bin/personalise.sh` always produces this same table. If your
> values ever change, you ran it with a different username.

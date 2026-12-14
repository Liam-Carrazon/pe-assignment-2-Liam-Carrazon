# Assignment 2 — Bring a company online (modules 6–10)

**3 of the 20 points · about 4 hours · deadline Monday 14 December 2026, 23:59**

## The situation

A small company moves its website to a server of its own, and you deliver that server: name resolution for the company domain, addresses for the office network, the website over HTTPS, a firewall, and a first look at two days of logs from the old web server. The previous administrator left something behind that is not right.

Everything you need was in labs 6 to 10 and the course texts. Like the January exam, nothing here tells you which commands to type.

## Before you start

1. Run `./bin/personalise.sh` and read `spec.md`. Every value below that says *your* comes from that file.
2. Put the resource limit from your spec in the Part 4 block of `docker-compose.yml` **before** you start the server (see the container notes for why).
3. Start the server and open a shell in it. The repository is `/lab` inside the server.

| Part | Time budget |
|---|---|
| Start | 15 min |
| 1. DNS and DHCP | 60 min |
| 2. Website and HTTPS | 60 min |
| 3. Firewall | 30 min |
| 4. Operations | 30 min |
| 5. The fault | 30 min |
| Hand in | 15 min |

If a part runs far over budget, move on.

## Part 1 — DNS and DHCP

Make the server authoritative for your domain. The forward zone has an SOA, an NS record for `ns1`, A records for `ns1` and `www` (both your server IP), and your extra name as a CNAME for `www`. A reverse zone for your office subnet has the PTR for your server IP. Both zones answer from outside the server, on your DNS port.

Configure DHCP for your office subnet: your range, your lease time, your server as DNS server, your domain as domain name. The DHCP server runs.

**Hand in:** `named.conf.local`, both zone files, `dhcpd.conf`.

## Part 2 — Website and HTTPS

Publish `www.<your domain>`, also answering to your extra name. The home page shows your company name. Serve it over HTTPS with a self-signed certificate that is valid for both names. Plain HTTP answers with a permanent redirect (301) to `https://www.<your domain>/`. The `Location` header may include your HTTPS host port or not. Both work from outside on your host ports.

**Hand in:** your virtual host file(s) and the certificate (`.crt`). Never the private key.

## Part 3 — Firewall

Incoming traffic is denied by default. Allow exactly the services from Parts 1 and 2, plus the extra rule from your spec, limited to its source. Everything from Parts 1 and 2 still works from outside.

**Hand in:** nothing extra; the evidence report shows your firewall.

## Part 4 — Operations

Show inside the server that your limit is enforced.

The old web server's log, different for every student, is `/var/log/apache2/old-server/access.log`. Answer the three questions in `submission/operations.md`, each with the command that produced the answer; without a command it counts as a guess.

- Q1. Which client IP caused the most 404 responses, and in which hour (log time)?
- Q2. When did the server start answering 503, and for which path?
- Q3. How many different client IPs visited on Tuesday 8 December?

**Hand in:** `docker-compose.yml`, `operations.md`.

## Part 5 — The fault

Exactly one thing on this server was left wrong. It shows when something you configured should work and does not. Find it, explain it and repair it **at the source**; if you repaired it before it bit you, show what it would have broken: a workaround that only hides the symptom, or that changes your own work to avoid it, is not a repair.

**Hand in:** `fault.md`, all sections of the template filled in.

## Lab container notes

- No service starts by itself. Start each one with `service <name> start` (`named`, `isc-dhcp-server`, `apache2`). After a configuration change use `reload` where possible. For Apache, `restart` fails in this container: use `stop` and then `start`.
- `docker compose stop` / `start` keeps your work, but afterwards nothing runs and UFW is `inactive`: start the services and enable UFW again.
- `docker compose down`, or `up` after a change to `docker-compose.yml`, gives you a **fresh server**: everything you configured inside it is gone and the fault is back. Keep your files in `/lab/submission/` as you go.
- There is no `dig` on most laptops. Test from outside with `./bin/outside.sh dig @host.docker.internal -p <your DNS port> <name>`. For the website, `curl` on your host works: `curl -m 5 -kI --resolve www.<domain>:<port>:127.0.0.1 https://www.<domain>:<port>/`.
- `Pool overlaps with other one on this address space`: another Docker network uses your subnet. Find it with `docker network ls` and remove it, or run `docker network prune`.
- `port is already allocated`: another container (often a lab) uses your port. Stop it (`docker ps`).
- Git Bash rewrites paths such as `/lab`: run `export MSYS_NO_PATHCONV=1` first, or work inside the server.

## Hand in

With the server running, on your host, in the repository folder:

```bash
./bin/collect-evidence.sh            # writes submission/report.txt
./check.sh                           # optional: only checks that files exist
git add submission/ docker-compose.yml spec.md .env
git commit -m "assignment 2: <what you did>"
git push
git archive --format=zip -o pe-assignment-2.zip HEAD submission/ docker-compose.yml spec.md .env
```

Upload `pe-assignment-2.zip` to the assignment on Toledo before **Monday 14 December 2026, 23:59**. The zip is your submission; the repository shows how you worked, so commit as you go. Read the warnings in `report.txt` first.

## How this is marked

| Criterion | Weight |
|---|---|
| DNS and DHCP | 20% |
| Website and HTTPS | 25% |
| Firewall | 15% |
| Operations | 15% |
| The fault | 15% |
| Working method | 10% |

Each criterion is marked at four levels (100, 67, 33 or 0%) from what `report.txt` and your files show. Working method: commits spread over your work, no secrets, `spec.md` and `.env` unchanged, a zip that matches a commit. The AI block in `fault.md` is required but carries no points. AI tools are allowed.

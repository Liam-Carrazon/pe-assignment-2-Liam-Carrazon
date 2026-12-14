# Part 4 - Operations

## Resource limit

```
$ cat /sys/fs/cgroup/cpu.max /sys/fs/cgroup/memory.max
75000 100000
268435456
```

0.75 CPU (75000/100000) and 256 MB memory (268435456 bytes), same as in my spec.

## Q1 - Which client IP caused the most 404 responses, and in which hour (log time)?

**Answer:** 198.51.100.222, with 1387 404s, all on 07/Dec/2026 between 04:00 and 04:59 (+0100).

**Command(s):**

```
awk '$9==404 {print $1}' /var/log/apache2/old-server/access.log | sort | uniq -c | sort -rn | head -3
awk -v ip=198.51.100.222 '$1==ip && $9==404 {print substr($4,2,14)}' /var/log/apache2/old-server/access.log | sort | uniq -c
```

## Q2 - When did the server start answering 503, and for which path?

**Answer:** From 08/Dec/2026:16:30:02 +0100, for /booking (all 361 503 responses are for /booking).

**Command(s):**

```
awk '$9==503' /var/log/apache2/old-server/access.log | head -1
awk '$9==503 {split($7,p,"?"); print p[1]}' /var/log/apache2/old-server/access.log | sort | uniq -c
```

## Q3 - How many different client IPs visited on Tuesday 8 December?

**Answer:** 2619

**Command(s):**

```
grep '\[08/Dec/2026' /var/log/apache2/old-server/access.log | awk '{print $1}' | sort -u | wc -l
```

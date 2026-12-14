#!/usr/bin/env python3
"""Writes the access log of the company's old web server (assignment 2).

Usage:  gen_access_log.py <seed> <out_path>

Two days (Monday 7 and Tuesday 8 December 2026) in Apache "combined" format.
The same seed always gives the same file, byte for byte.
"""
import math
import random
import sys
from datetime import datetime, timedelta, timezone

TZ = timezone(timedelta(hours=1))
START = datetime(2026, 12, 7, 0, 0, 0, tzinfo=TZ)
DAYS = 2
BASE_PER_HOUR = 700

BROWSERS = [
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_6) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15",
    "Mozilla/5.0 (X11; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0",
    "Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
    "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36",
]
CRAWLER_UAS = ["ExampleBot/2.1 (+https://bot.example.org/info)",
               "SiteIndexer/4.0 (+https://indexer.example.net)"]
SCANNER_UAS = ["python-requests/2.32.3", "Go-http-client/1.1", "curl/8.5.0"]
PAGES = ["/about.html", "/contact.html", "/services.html", "/team.html",
         "/prices.html", "/news.html", "/faq.html", "/jobs.html"]
BURST_PATHS = ["/search", "/api/stock", "/api/prices", "/booking", "/contact-form"]
SCAN_PATHS = ["/wp-login.php", "/.env", "/phpmyadmin/", "/admin.php", "/.git/config",
              "/wp-admin/", "/xmlrpc.php", "/config.php", "/backup.zip", "/.aws/credentials",
              "/vendor/phpunit/phpunit/src/Util/PHP/eval-stdin.php", "/cgi-bin/luci"]
SIZES = {"/": 18412, "/index.html": 18412, "/css/site.css": 9211, "/js/site.js": 31840,
         "/img/logo.png": 7412}


def fmt(ip, t, method, path, status, size, ref, ua):
    ts = t.strftime("%d/%b/%Y:%H:%M:%S %z")
    return (f'{ip} - - [{ts}] "{method} {path} HTTP/1.1" {status} '
            f'{size if size > 0 else "-"} "{ref}" "{ua}"\n')


def generate(seed):
    rng = random.Random(seed)

    def ip_in(prefix):
        return f"{prefix}.{rng.randint(1, 254)}"

    scanner_ip = ip_in(rng.choice(["203.0.113", "198.51.100"]))
    crawler_ip = ip_in("192.0.2")
    clients = set()
    pool_size = rng.randint(2500, 4000)
    while len(clients) < pool_size:
        ip = f"{rng.choice([81, 84, 87, 91, 94, 109, 178, 193, 212])}.{rng.randint(0, 255)}." \
             f"{rng.randint(0, 255)}.{rng.randint(1, 254)}"
        clients.add(ip)
    clients = sorted(clients)
    rng.shuffle(clients)
    client_ua = {ip: rng.choice(BROWSERS) for ip in clients}
    # a few regulars, many one-off visitors: not every client shows up every day
    cum, acc = [], 0.0
    for i in range(len(clients)):
        acc += 1 / (i + 1) ** 0.75
        cum.append(acc)

    burst_path = rng.choice(BURST_PATHS)
    burst_from = START + timedelta(days=rng.randint(0, 1), hours=rng.randint(9, 16),
                                   minutes=rng.randint(0, 50))
    burst_to = burst_from + timedelta(minutes=rng.randint(14, 28))
    scan_from = START + timedelta(days=rng.randint(0, 1), hours=rng.randint(1, 5),
                                  minutes=rng.randint(2, 40), seconds=rng.randint(0, 59))
    peak_from = START + timedelta(days=rng.randint(0, 1), hours=rng.choice([19, 20, 21]))
    host = "http://www.example.lab/"

    def hour_factor(t):
        h = t.hour + t.minute / 60
        day = 0.2 + 0.8 * max(0.0, math.sin((h - 6) / 18 * math.pi)) ** 1.5
        return day + 0.5 * math.exp(-((h - 20.5) ** 2) / 4)

    def normal(t):
        ip = rng.choices(clients, cum_weights=cum)[0]
        r = rng.random()
        ref, method = "-", "GET"
        if r < 0.25:
            path = rng.choice(["/", "/index.html"])
        elif r < 0.45:
            path, ref = rng.choice(PAGES), host
        elif r < 0.62:
            path, ref = rng.choice(["/css/site.css", "/js/site.js", "/img/logo.png"]), host
        elif r < 0.66:
            path = "/favicon.ico"
        elif r < 0.84:
            path, ref = rng.choice(BURST_PATHS), host
            if path in ("/booking", "/contact-form") and rng.random() < 0.4:
                method = "POST"
            if path == "/search":
                path += "?q=" + rng.choice(["opening+hours", "price", "team", "route", "jobs"])
        else:
            path, ref = f"/img/photos/{rng.randint(1, 40)}.jpg", host
        status = 200
        size = SIZES.get(path, rng.randint(3_000, 24_000))
        if path.startswith("/img/photos/"):
            size = rng.randint(40_000, 160_000)
        if path == "/favicon.ico":
            status, size = 404, 196
        elif burst_from <= t < burst_to and path.split("?")[0] == burst_path and rng.random() < 0.9:
            status, size = 503, 299
        elif path in ("/css/site.css", "/js/site.js", "/img/logo.png") and rng.random() < 0.35:
            status, size = 304, 0
        elif rng.random() < 0.004:
            status, size = 404, 196
        return fmt(ip, t, method, path, status, size, ref, client_ua[ip])

    lines = []
    t, end = START, START + timedelta(days=DAYS)
    while t < end:
        rate = BASE_PER_HOUR / 60 * hour_factor(t)
        if peak_from <= t < peak_from + timedelta(hours=1):
            rate *= 1 + 3.5 * math.exp(-((t - peak_from).total_seconds() / 60) / 20)
        for _ in range(max(0, int(rng.gauss(rate, math.sqrt(rate))))):
            ts = t + timedelta(seconds=rng.randint(0, 59))
            lines.append((ts, normal(ts)))
        if burst_from <= t < burst_to:
            # the failing path: visitors retry, so it gets far more requests than usual
            for _ in range(rng.randint(15, 35)):
                ts = t + timedelta(seconds=rng.randint(0, 59))
                if ts < burst_from:
                    continue
                ip = rng.choices(clients, cum_weights=cum)[0]
                path = burst_path + ("?q=price" if burst_path == "/search" else "")
                method = "POST" if burst_path in ("/booking", "/contact-form") else "GET"
                status, size = (503, 299) if rng.random() < 0.9 else (200, rng.randint(3_000, 24_000))
                lines.append((ts, fmt(ip, ts, method, path, status, size, host, client_ua[ip])))
        t += timedelta(minutes=1)

    # crawler: the most requests of any client, all of them harmless
    cua = rng.choice(CRAWLER_UAS)
    for i in range(DAYS * 24 * 60 // 2):
        ts = START + timedelta(minutes=2 * i, seconds=rng.randint(0, 119))
        for _ in range(rng.choice([1, 1, 2])):
            path = rng.choice(PAGES + ["/", "/sitemap.xml", "/robots.txt"])
            lines.append((ts, fmt(crawler_ip, ts, "GET", path, 200,
                                  SIZES.get(path, rng.randint(900, 24_000)), "-", cua)))

    # scanner: a few minutes of probing for well-known weak spots
    sua = rng.choice(SCANNER_UAS)
    ts = scan_from
    for _ in range(rng.randint(900, 1400)):
        ts += timedelta(milliseconds=rng.randint(150, 450))
        path = rng.choice(SCAN_PATHS)
        if rng.random() < 0.5:
            path = path.rstrip("/") + rng.choice(["", ".bak", ".old", "~", "/index.php"])
        lines.append((ts, fmt(scanner_ip, ts, "GET", path, 404, 196, "-", sua)))

    lines.sort(key=lambda x: x[0])
    return "".join(line for _, line in lines)


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: gen_access_log.py <seed> <out_path>")
    text = generate(int(sys.argv[1]))
    with open(sys.argv[2], "w", encoding="ascii", newline="\n") as f:
        f.write(text)
    print(f"{text.count(chr(10))} lines written to {sys.argv[2]}")


if __name__ == "__main__":
    main()

# Server / deploy notes (Oracle Cloud + nginx)

Production is served by **nginx 1.18 (Ubuntu)** on `80.225.230.234` (ssh alias `wings`).
The static marketing site is the content of `site/`; `/pack-studio/*` is the separate
Next.js app (`darshanng1/wingsforshare-pack-studio`, basePath `/pack-studio`).

## 1. Find the webroot and how it is deployed (run once on the server)

```bash
echo "== nginx roots =="
sudo grep -rhn "root " /etc/nginx/sites-enabled/ /etc/nginx/conf.d/ 2>/dev/null | grep -v '#'

echo "== git checkouts =="
for d in /var/www/* /var/www/html /home/ubuntu/* /opt/*; do
  [ -d "$d/.git" ] && echo "$d | $(git -C "$d" remote get-url origin 2>/dev/null) | $(git -C "$d" log -1 --format='%h %ci %s' 2>/dev/null) | dirty:$(git -C "$d" status --porcelain 2>/dev/null | wc -l)"
done

echo "== include files =="
ls -la /etc/nginx/snippets/ 2>/dev/null
```

## 2. Update from GitHub after a push

The Oracle box has TWO copies, both under `/home/ubuntu`:

| Path | Role |
|---|---|
| `/home/ubuntu/Wingsforshare` | git checkout of `darshanng1/Wingsforshare` |
| `/var/www/wingsforshare-v2` | **nginx webroot** (plain copy, owned by `ubuntu`; contains `pack-studio/` Next app + `favicon.ico` which are NOT in the repo) |

The webroot is **not** updated by `git pull` alone. One command does both (pull + sync `site/` → webroot, preserving `pack-studio/`):

```bash
cd /home/ubuntu/Wingsforshare && ./deploy/deploy.sh
```

Or by hand:

```bash
cd /home/ubuntu/Wingsforshare
git fetch origin main && git reset --hard origin/main
rsync -a --delete --exclude 'pack-studio/' --exclude 'favicon.ico' --exclude 'README.md' ./site/ /var/www/wingsforshare-v2/
```

## 3. Apply the legacy redirects

```bash
sudo mkdir -p /etc/nginx/snippets
sudo cp deploy/nginx/legacy-redirects.conf /etc/nginx/snippets/wfs-legacy-redirects.conf
# add this line inside the wingsforshare.com server { } block, at the top:
#   include /etc/nginx/snippets/wfs-legacy-redirects.conf;
sudo nginx -t && sudo systemctl reload nginx

# verify (each should print 301 and the new location):
for p in team careers privacy-policy terms-of-service cookie-policy products service \
         industries/finance industries/ecommerce industries/real-estate \
         services/mobile-apps services/business-automation services/analytics \
         services/smm services/web-design services/marketing; do
  curl -s -o /dev/null -w "%{http_code} %{redirect_url}  /$p\n" "https://wingsforshare.com/$p"
done
```

## 4. Google Search Console checklist (root cause of zero Google index, 2027-01-01)

Google currently returns **0 results** for `site:wingsforshare.com` (Bing/DDG have ~60 pages).
Run these in Search Console → property `wingsforshare.com`:

1. **Sitemaps** → is `https://wingsforshare.com/sitemap.xml` listed with status *Success*? If not,
   submit it.
2. **Pages** (Page indexing) → read the "Why pages aren't indexed" reasons. Typical ones:
   *Crawled – currently not indexed*, *Discovered – currently not indexed*,
   *Excluded by 'noindex' tag*, *Alternate page with proper canonical tag*.
3. **Settings → Crawl stats** → does Googlebot hit the site at all? What status codes?
4. **Security & Manual actions** → confirm "No issues detected".
5. **URL inspection** → `https://wingsforshare.com/` → *Request indexing*; repeat for
   `/services/`, `/services/seo/`, `/services/web-development/`, `/work/`, `/contact/`.
6. **Bing Webmaster Tools** → Sitemaps → submit `sitemap.xml` (Bing already indexed ~60 pages).

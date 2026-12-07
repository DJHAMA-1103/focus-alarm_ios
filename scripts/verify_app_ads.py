import argparse
from pathlib import Path
import re
import urllib.parse
import urllib.request


class HTTPSRedirects(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if urllib.parse.urlsplit(newurl).scheme != "https":
            raise ValueError("The app-ads.txt redirect must use HTTPS.")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def read_public_file(marketing_url):
    url = urllib.parse.urlsplit(marketing_url)
    if url.scheme != "https" or not url.hostname or url.username is not None:
        raise ValueError("Provide the public HTTPS App Store marketing URL.")
    ads_url = urllib.parse.urlunsplit(("https", url.netloc, "/app-ads.txt", "", ""))
    with urllib.request.build_opener(HTTPSRedirects()).open(ads_url, timeout=20) as response:
        if response.status != 200 or response.headers.get_content_type() == "text/html":
            raise ValueError(f"{ads_url} must return a text file with HTTP 200.")
        return response.read().decode("utf-8-sig")


def verify_publisher(body, app_id):
    match = re.fullmatch(r"ca-app-(pub-[0-9]{16})~[0-9]{10}", app_id)
    if not match or match[1] == "pub-3940256099942544":
        raise ValueError("Provide the production iOS AdMob app ID.")
    expected = ["google.com", match[1], "direct", "f08c47fec0942fa0"]
    for row in body.splitlines():
        fields = [field.strip().lower() for field in row.partition("#")[0].split(",")]
        if fields == expected:
            return match[1]
    raise ValueError(f"Missing the Google DIRECT entry for {match[1]} in app-ads.txt.")


def main():
    parser = argparse.ArgumentParser(description="Check that app-ads.txt authorizes the AdMob release publisher.")
    parser.add_argument("--app-id", required=True)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--marketing-url")
    source.add_argument("--file", type=Path)
    args = parser.parse_args()
    try:
        body = read_public_file(args.marketing_url) if args.marketing_url else args.file.read_text(encoding="utf-8-sig")
        publisher = verify_publisher(body, args.app_id)
    except (ValueError, OSError) as error:
        parser.exit(1, f"app-ads.txt verification failed: {error}\n")
    print(f"Verified Google DIRECT entry for {publisher}.")


if __name__ == "__main__":
    main()

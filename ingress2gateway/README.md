# ingress2gateway - Offline Conversion Tool

This directory contains the ingress2gateway binary for offline Ingress to HTTPRoute conversion.

## Files

- `ingress2gateway-linux-amd64` - Linux amd64 binary (placeholder)
- `ingress2gateway-windows-amd64.exe` - Windows amd64 binary (placeholder)
- `README.md` - This file

## Usage

```bash
# Linux - make executable and run
chmod +x ingress2gateway-linux-amd64
./ingress2gateway-linux-amd64 print --input-file YOUR_INGRESS.yaml --providers=ingress-nginx

# Windows
ingress2gateway-windows-amd64.exe print --input-file YOUR_INGRESS.yaml --providers=ingress-nginx
```

## Getting the Binary

On an online machine, download the binary:

```bash
# Linux amd64
curl -sL https://github.com/kubernetes-sigs/ingress2gateway/releases/download/v1.0.0/ingress2gateway-linux-amd64 -o ingress2gateway-linux-amd64

# Windows amd64
curl -sL https://github.com/kubernetes-sigs/ingress2gateway/releases/download/v1.0.0/ingress2gateway-windows-amd64.exe -o ingress2gateway-windows-amd64.exe

# macOS amd64 (if needed)
curl -sL https://github.com/kubernetes-sigs/ingress2gateway/releases/download/v1.0.0/ingress2gateway-darwin-amd64 -o ingress2gateway-darwin-amd64
```

Then transfer to the air-gapped environment.

## Version

ingress2gateway Version: **v1.0.0**

## Source

https://github.com/kubernetes-sigs/ingress2gateway/releases/tag/v1.0.0
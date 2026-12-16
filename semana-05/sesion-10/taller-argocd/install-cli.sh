#!/usr/bin/env bash
set -euo pipefail

if command -v argocd >/dev/null 2>&1; then
  echo "La CLI argocd ya está instalada."
  argocd version --client
  exit 0
fi

uname_s="$(uname -s)"
uname_m="$(uname -m)"

case "$uname_s" in
  Darwin) os="mac" ;;
  MINGW*|MSYS*|CYGWIN*) os="windows" ;;
  *)
    echo "Sistema no soportado: ${uname_s}. Este script cubre macOS y Windows (Git Bash)."
    exit 1
    ;;
esac

case "$uname_m" in
  x86_64|amd64) arch="amd64" ;;
  arm64|aarch64) arch="arm64" ;;
  *)
    echo "Arquitectura no soportada: ${uname_m}."
    exit 1
    ;;
esac

base="https://github.com/argoproj/argo-cd/releases/latest/download"

if [[ "$os" == "mac" ]]; then
  if command -v brew >/dev/null 2>&1; then
    echo "Instalando argocd con Homebrew..."
    HOMEBREW_NO_AUTO_UPDATE=1 brew install argocd
  else
    echo "Descargando argocd para macOS (${arch})..."
    tmp="$(mktemp)"
    trap 'rm -f "$tmp"' EXIT
    curl -fsSL -o "$tmp" "${base}/argocd-darwin-${arch}"
    sudo install -m 555 "$tmp" /usr/local/bin/argocd
  fi
else
  if [[ "$arch" == "arm64" ]]; then
    echo "En Windows ARM se instala el binario amd64 publicado por Argo CD."
    arch="amd64"
  fi
  echo "Descargando argocd para Windows..."
  install_dir="${HOME}/bin"
  mkdir -p "$install_dir"
  curl -fsSL -o "${install_dir}/argocd.exe" "${base}/argocd-windows-${arch}.exe"
  chmod +x "${install_dir}/argocd.exe"
  case ":${PATH}:" in
    *":${install_dir}:"*) ;;
    *) echo "Abre una terminal nueva de Git Bash para usar argocd." ;;
  esac
fi

if command -v argocd >/dev/null 2>&1; then
  argocd version --client
elif [[ -x "${HOME}/bin/argocd.exe" ]]; then
  "${HOME}/bin/argocd.exe" version --client
fi

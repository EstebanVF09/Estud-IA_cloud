FROM python:3.12-slim-bookworm

ARG TARGETARCH
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && case "$TARGETARCH" in \
         arm64) AWS_ARCH=aarch64 ;; \
         amd64) AWS_ARCH=x86_64 ;; \
         *) echo "unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
       esac \
    && curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${AWS_ARCH}.zip" -o /tmp/awscliv2.zip \
    && unzip -q /tmp/awscliv2.zip -d /tmp \
    && /tmp/aws/install \
    && pip install --no-cache-dir 'ansible-core>=2.17,<2.20' \
    && rm -rf /var/lib/apt/lists/* /tmp/aws /tmp/awscliv2.zip

WORKDIR /workspace
CMD ["ansible-playbook", "--version"]

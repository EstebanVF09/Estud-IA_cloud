FROM public.ecr.aws/amazonlinux/amazonlinux:2023-minimal

# Docker BuildKit sets TARGETARCH to arm64 or amd64.
# AWS publishes a matching package; the x86_64 RPM does not run on Apple Silicon.
ARG TARGETARCH

RUN dnf install -y curl-minimal \
    && case "$TARGETARCH" in \
         arm64) ARCH=aarch64 ;; \
         amd64) ARCH=x86_64 ;; \
         *) echo "unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
       esac \
    && curl -fsSL -o /tmp/aws-emulator.rpm \
         "https://downloads.aws.com/aws-emulator/packages/aws-emulator/LTS/latest/aws-emulator-${ARCH}.rpm" \
    && rpm -i /tmp/aws-emulator.rpm \
    && rm /tmp/aws-emulator.rpm \
    && dnf clean all \
    && mkdir -p /home/emulator \
    && chown 1000:1000 /home/emulator

USER 1000
ENV HOME=/home/emulator \
    EMULATOR_BIND_ADDRESS=0.0.0.0
EXPOSE 9297
ENTRYPOINT ["aws-emulator"]

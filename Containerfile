ARG BASE_IMAGE=ghcr.io/ublue-os/aurora:stable

FROM scratch AS ctx
COPY build.sh /build.sh
COPY signing /signing
COPY system_files /system_files
COPY updater_config /updater_config

FROM ${BASE_IMAGE}

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build.sh

RUN bootc container lint

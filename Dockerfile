# Fork build of minisatip on top of the linuxserver.io image: same
# RUN_OPTS, PUID/PGID and /config, only /app/satip is replaced.
ARG BASE_IMAGE=lscr.io/linuxserver/minisatip:latest

FROM catalinii/minisatip-build-image:latest AS build
ARG VERSION=""
WORKDIR /src
COPY . .
# Static binary: CI+ (libcrypto.a) and CSA (libdvbcsa.a) linked in
RUN apt-get update -qq && \
    apt-get install -y -qq libssl-dev libdvbcsa-dev >/dev/null && \
    cmake -B build . -DCMAKE_BUILD_TYPE=Release -DSTATIC=ON -DDDCI=ON \
        -DDVBCA=ON -DDVBCSA=ON ${VERSION:+-DVERSION_STRING=$VERSION} && \
    grep -q "^DVBCA:BOOL=ON" build/CMakeCache.txt && \
    grep -q "^DVBCSA:BOOL=ON" build/CMakeCache.txt && \
    make -C build -j"$(nproc)" && \
    strip build/minisatip && \
    file build/minisatip | grep -q "statically linked"

FROM ${BASE_IMAGE}
COPY --from=build /src/build/minisatip /app/satip/minisatip
COPY --from=build /src/html /app/satip/html

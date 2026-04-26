FROM ubuntu:22.04

ARG DEBIAN_FRONTEND=noninteractive

ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG http_proxy
ARG https_proxy
ARG NO_PROXY
ARG no_proxy

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

RUN set -eux; \
    sed -i \
      -e 's#http://archive.ubuntu.com/ubuntu/#http://mirrors.tuna.tsinghua.edu.cn/ubuntu/#g' \
      -e 's#https://archive.ubuntu.com/ubuntu/#http://mirrors.tuna.tsinghua.edu.cn/ubuntu/#g' \
      -e 's#http://security.ubuntu.com/ubuntu/#http://mirrors.tuna.tsinghua.edu.cn/ubuntu/#g' \
      -e 's#https://security.ubuntu.com/ubuntu/#http://mirrors.tuna.tsinghua.edu.cn/ubuntu/#g' \
      /etc/apt/sources.list; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      ack \
      antlr3 \
      asciidoc \
      autoconf \
      automake \
      autopoint \
      bash \
      binutils \
      bison \
      build-essential \
      bzip2 \
      ca-certificates \
      ccache \
      clang \
      cmake \
      cpio \
      curl \
      device-tree-compiler \
      diffutils \
      fakeroot \
      fastjar \
      file \
      findutils \
      flex \
      g++ \
      g++-multilib \
      gawk \
      gcc \
      gcc-multilib \
      genisoimage \
      gettext \
      git \
      gperf \
      haveged \
      help2man \
      intltool \
      jq \
      lib32gcc-s1 \
      libc6-dev-i386 \
      libelf-dev \
      libexpat1-dev \
      libffi-dev \
      libglib2.0-dev \
      libgmp-dev \
      libgnutls28-dev \
      libltdl-dev \
      libmpc-dev \
      libmpfr-dev \
      libncurses-dev \
      libpython3-dev \
      libreadline-dev \
      libssl-dev \
      libtool \
      libxml-parser-perl \
      libyaml-dev \
      lld \
      llvm \
      locales \
      make \
      nano \
      ninja-build \
      p7zip \
      p7zip-full \
      patch \
      perl \
      pkgconf \
      python3 \
      python3-dev \
      python3-distutils \
      python3-docutils \
      python3-pip \
      python3-ply \
      python3-pyelftools \
      python3-setuptools \
      qemu-utils \
      re2c \
      rsync \
      scons \
      squashfs-tools \
      subversion \
      sudo \
      swig \
      tar \
      texinfo \
      time \
      uglifyjs \
      unzip \
      vim \
      wget \
      xxd \
      xmlto \
      xz-utils \
      zlib1g-dev \
      zstd; \
    rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    useradd -m -u 1000 -s /bin/bash builder; \
    echo "builder ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/builder; \
    chmod 0440 /etc/sudoers.d/builder; \
    mkdir -p /work /output; \
    chown -R builder:builder /work /output

WORKDIR /work

COPY build.sh /usr/local/bin/build-openwrt
RUN chmod +x /usr/local/bin/build-openwrt

ENTRYPOINT ["/usr/local/bin/build-openwrt"]

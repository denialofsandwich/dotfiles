FROM ubuntu:26.04 AS base

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
  build-essential \
  procps \
  curl \
  file \
  git \
  openssh-client \
  ca-certificates \
  locales \
  libicu78 \
  && locale-gen en_US.UTF-8 \
  && rm -rf /var/lib/apt/lists/*

ENV LANG=en_US.UTF-8 \
  LANGUAGE=en_US:en \
  LC_ALL=en_US.UTF-8 \
  NONINTERACTIVE=1 \
  HOMEBREW_NO_ENV_HINTS=1

ARG USERNAME=dev
ARG USER_UID=1000
ARG USER_GID=1000
RUN userdel -r ubuntu 2>/dev/null || true; groupdel ubuntu 2>/dev/null || true
RUN mkdir -p /etc/skel-empty \
  && groupadd --gid "$USER_GID" "$USERNAME" \
  && useradd --create-home --skel /etc/skel-empty --shell /bin/bash \
  --uid "$USER_UID" --gid "$USER_GID" "$USERNAME"

RUN mkdir -p /home/linuxbrew && chown "$USERNAME:$USERNAME" /home/linuxbrew
COPY --chown=$USERNAME:$USERNAME . /home/$USERNAME/dotfiles

USER $USERNAME
WORKDIR /home/$USERNAME

ENV HOME=/home/$USERNAME \
  OVERRIDE_HISTDIR=/home/$USERNAME/.local/state \
  PATH="/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin:/home/$USERNAME/.local/bin:${PATH}"

RUN MODULE_GROUP="DEVC_BASE" /home/$USERNAME/dotfiles/setup.sh \
  && curl -fsSL https://raw.githubusercontent.com/kovidgoyal/kitty/master/terminfo/kitty.terminfo \
  | tic -x -o ~/.terminfo -

FROM base AS ide
USER root
RUN ln -s /home/linuxbrew/.linuxbrew/bin/zsh /usr/bin/zsh \
  && printf '/bin/zsh\n/usr/bin/zsh\n' >>/etc/shells
USER $USERNAME
RUN MODULE_GROUP="DEVC_IDE" /home/$USERNAME/dotfiles/setup.sh
ENV LOCAL_ENV_AUTO_TRUST=1
CMD ["zsh"]

FROM base AS claude
RUN MODULES="claude" ~/dotfiles/setup.sh
ENV LOCAL_ENV_AUTO_TRUST=1
CMD ["bash", "-c", "claude"]

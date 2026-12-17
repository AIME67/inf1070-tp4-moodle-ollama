FROM debian:trixie

LABEL maintainer='tsheke_shele.johnny@uqam.ca'
LABEL description='image container TPs INF1070'

ENV container=docker \
    DEBIAN_FRONTEND=noninteractive
RUN apt update && apt install -y locales findutils iproute2 python3 python3-apt sudo systemd \
        curl nano micro procps tree jq stress wget gnupg dos2unix iputils-ping \
		unzip 7zip zip \
	&& localedef -i fr_CA -c -f UTF-8 -A /usr/share/locale/locale.alias fr_CA.UTF-8 
ENV LANG fr_CA.utf8
ENV TZ=America/Montreal

RUN apt update && apt install -y man manpages-fr wfrench vim vim-common tzdata \
        openssl lsb-release tree

RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# Créer un utilisateur 'etudiant' avec le mot de passe 'INF1070pass'

RUN useradd -m -g adm -c "nom complet" -G sudo -d /home/etudiant -s /bin/bash -p `(echo "INF1070pass" |openssl passwd -1 -stdin)` etudiant

COPY .bashrc /root/
COPY .bashrc /home/etudiant/
WORKDIR /home/etudiant/

VOLUME [ "/sys/fs/cgroup" ]

ENTRYPOINT [ "/lib/systemd/systemd" ]
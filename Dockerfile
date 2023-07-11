FROM perl:5.38 AS runtime
MAINTAINER Mose Schmiedel <mose@schmiednet.de>

# production system dependencies:
# - DBD::Pg
# - Net::SSLeay
RUN apt-get update -y && apt-get upgrade -y && apt-get install -y \
    libpq-dev \
    libssl-dev zlib1g-dev \
      && true


WORKDIR /usr/src/coocook

COPY cpanfile .
RUN cpanm --verbose --notest --installdeps .
RUN cpanm --verbose --notest DBD::Pg DateTime::Format::Pg

COPY . .

RUN script/coocook_install_web_dependencies.pl

ENTRYPOINT [ "script/coocook_server.pl", "-d" ]

EXPOSE 3000



FROM runtime AS devel
MAINTAINER Mose Schmiedel <mose@schmiednet.de>

# dev system dependencies
RUN apt-get update -y && apt-get upgrade -y && apt-get install -y \
      sqlite3 \
      && true

WORKDIR /usr/src/coocook

RUN cpanm --notest --installdeps --with-suggests --with-recommmends --with-develop .

COPY script/coocook_docker.pl script/coocook_docker.pl

ENTRYPOINT [ "script/coocook_docker.pl" ]

EXPOSE 3000

CMD [ "help" ]

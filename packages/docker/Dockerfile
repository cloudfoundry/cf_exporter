FROM        gcr.io/distroless/static-debian13:latest@sha256:4c2cd1dee442c9a99924a378c7c126fac8fef14771579ef567c3f2bdd7a5122a
MAINTAINER  Ferran Rodenas <frodenas@gmail.com>

ADD cf_exporter /bin/cf_exporter

ENTRYPOINT ["/bin/cf_exporter"]
EXPOSE     9193

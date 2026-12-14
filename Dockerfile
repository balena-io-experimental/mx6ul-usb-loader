FROM debian:trixie-slim

WORKDIR /usr/src/app/


RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates libusb-1.0-0-dev git build-essential usbrelay usbutils ssh tar pkg-config && \
 git clone https://github.com/boundarydevices/imx_usb_loader.git && \
 cd imx_usb_loader && \
 git checkout c598fd1 && \
 rm -rf /var/lib/apt/lists/*

RUN dpkg --compare-versions "$(dpkg-query -W -f='${Version}' ca-certificates)" ge 20250419+deb13u1

COPY ./assets.tar.gz /usr/src/app/
COPY ./script.sh /usr/src/app/

RUN cd /usr/src/app/imx_usb_loader && \
 tar xf /usr/src/app/assets.tar.gz && \
 cp -r assets/* . && \
 make

CMD ["bash", "script.sh"]

#!/bin/bash

set -e

zip -r /archives/xfusioncorp_media.zip /var/www/html/media

scp -o BatchMode=yes /archives/xfusioncorp_media.zip natasha@ststor01:/archives/

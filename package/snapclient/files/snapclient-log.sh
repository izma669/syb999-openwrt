#!/bin/sh
/usr/bin/snapclient "$@" 2>&1 | grep -v -E 'Failed to get chunk|No chunk received'

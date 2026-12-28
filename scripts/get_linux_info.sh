#!/bin/bash

get_linux_info() {
	if [ -f /etc/os-release ]; then
		# Load OS information
		. /etc/os-release
		if [ -n "$PRETTY_NAME" ]; then
			echo "Linux Distribution: $PRETTY_NAME"
		fi
		if [ -n "$VERSION_ID" ]; then
			echo "Version: $VERSION_ID"
		fi
	elif [ -f /etc/lsb-release ]; then
		# Load LSB information
		. /etc/lsb-release
		if [ -n "$DISTRIB_DESCRIPTION" ]; then
			echo "Linux Distribution: $DISTRIB_DESCRIPTION"
		fi
	elif [ -f /etc/arch-release ]; then
		# Arch Linux
		echo "Linux Distribution: Arch Linux"
		echo "Version: $(uname -r)"
	else
		echo "Unknown Linux Distribution"
	fi
}

get_linux_info

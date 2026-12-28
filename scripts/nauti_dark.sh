#!/bin/bash

# Set the D-Bus session socket explicitly
DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
export DBUS_SESSION_BUS_ADDRESS

# Start Nautilus with the dark theme
GTK_THEME=Adwaita:dark nautilus


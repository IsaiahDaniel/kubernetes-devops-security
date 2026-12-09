#!/bin/bash

set -eo pipefail

JENKINS_URL="http://localhost:8080"
JENKINS_USER="easy_daniels"

COOKIE_JAR=$(mktemp)
trap 'rm -f "$COOKIE_JAR"' EXIT

echo "Getting Jenkins CSRF crumb..."



CRUMB_RESPONSE=$(curl -fsS \
    --cookie-jar "$COOKIE_JAR" \
    -u "$JENKINS_USER" \
    "$JENKINS_URL/crumbIssuer/api/json")

JENKINS_CRUMB=$(echo "$CRUMB_RESPONSE" | jq -er '.crumb')

echo "CSRF crumb retrieved."

echo "Generating API token..."

# TOKEN_RESPONSE=$(curl -fsS -X POST \
#     -H "Jenkins-Crumb:$JENKINS_CRUMB" \
#     --cookie "$COOKIE_JAR" \
#     -u "$JENKINS_USER" \
#     "$JENKINS_URL/me/descriptorByName/jenkins.security.ApiTokenProperty/generateNewToken?newTokenName=plugin-installer")

TOKEN_RESPONSE=$(curl -fsS -X POST \
    -H "Jenkins-Crumb:$JENKINS_CRUMB" \
    --cookie "$COOKIE_JAR" \
    -u "$JENKINS_USER" \
    "$JENKINS_URL/me/descriptorByName/jenkins.security.ApiTokenProperty/generateNewToken?newTokenName=plugin-installer")

echo "API token generated."

echo "API token generated."

echo "Installing plugins..."

while IFS= read -r plugin || [[ -n "$plugin" ]]; do

    [[ -z "$plugin" || "$plugin" =~ ^# ]] && continue

    echo "........Installing ${plugin} .."

    curl -fsS -X POST \
        --data "<jenkins><install plugin='${plugin}' /></jenkins>" \
        -H 'Content-Type: text/xml' \
        "$JENKINS_URL/pluginManager/installNecessaryPlugins" \
        --user "$JENKINS_USER:$JENKINS_TOKEN"

    echo "Installation request sent for $plugin"

done < plugins.txt

echo "Plugin installation requests completed."
echo "Check Jenkins Update Center for installation status."
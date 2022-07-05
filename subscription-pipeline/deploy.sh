#!/bin/zsh

#set -e
#set -x

NC='\033[0m'
err(){
    local red='\033[0;31m'
    echo -e "$red$1$NC"
}
warn(){
    local yellow='\033[1;33m'
    echo -e "$yellow$1$NC"
}
success(){
    local green='\033[1;32m'
    echo -e "$green$1$NC"
}

usage()
{
  [ $# -ge 1 ] && err "   $1"
  USAGE=" Usage: deploy.sh -f <config file> [-a <action | plan,apply,destroy>]
  "
  err "$USAGE"
    exit 1
}

while getopts "f:a:u" arg
do
    case "${arg}" in
    f) CONFIG_FILE_NAME="$OPTARG";;
    a) ACTION="$OPTARG";;
    u) UPGRADE="true";;
    *) usage ;;
    esac
done

CONFIG_FILE="$CONFIG_FILE_NAME"
echo "$CONFIG_FILE"

POLICY_PROFILES=`jq -r '.policy_profiles[]' $CONFIG_FILE`
[[ "$POLICY_PROFILES" == null ]] && usage "missing policy_profiles in config file"



PROFILE_TO_LOAD=""
for profile in "$POLICY_PROFILES";do
   echo "$profile"
  [ -r /Users/skyljj/Documents/code/ms/configstore/policy_profile/$profile.json ] && PROFILE_TO_LOAD+="-e @/Users/skyljj/Documents/code/ms/configstore/policy_profile/$profile.json"
  [ -r /Users/skyljj/Documents/code/ms/configstore/policy_profile/$profile.yml ] && PROFILE_TO_LOAD+="-e @/Users/skyljj/Documents/code/ms/configstore/policy_profile/$profile.yml"
done

echo "$PROFILE_TO_LOAD"

ansible-playbook main.yml -e "@$CONFIG_FILE" $PROFILE_TO_LOAD -e "tf_action=$ACTION" -e "tf_upgrade=$UPGRADE"

DEPLOYMENT_RES=$?
echo "Result of ansible playbook: $DEPLOYMENT_RES"


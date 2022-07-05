#!/usr/bin/bash

#set -e
#set -x

NC='\033[0m' # No Color
err(){
    local red='\033[0;31m'
    echo -e "$red$1$NC"
}
warn(){
    local yellow='\033[1;33m'
    echo -e "$yellow$1$NC"
}
success (){
    local green='\033[1;32m'
    echo -e "$green$1$NC"
}



if [ `whoami` != "maga-q" ]; then
    warn "Process must be run as 'maga-g'. Please execute the below commands to suu and re-run the script."
    echo
    success "1. SUU to 'maga-q':"
    echo
    echo "suu -t -r 'Running Azure subscription pipeline.' maga-q"
    echo
    success "2. Change to the current directoy:"
    echo
    echo " cd $PWD"
    echo
    success "3. Then re-run the command:"
    echo
    echo " $0 $*"
    echo

    exit 1
fi

## HOME needs to be redirected to /var/tmp/$USER as proid homedir is read only
export HOME="/var/tmp/$USER"

# Set PATH to commands
JQ_PATH=/ms/dist/3rd/PROJ/jq/1.6/exec/bin
GIT_PATH=/ms/dist/fst/PROJ/git/2.24.1/bin
export PATH=$JQ_PATH:$GIT_PATH:$PATH

BASEDIR=$(dirname $(realpath -s $0))

STATEFILEDIR_ROOT_DEV="/v/region/na/appl1/cloud/tfstate/data/dev"
# STATEFILEDIR_ROOT_PROD="/v/region/na/appl/cloud/tfstate/data/prod”
CONFIGSTORE_REPO="http://$USER@stashblue.ms.com/atlassian-stash/scm/cloud_automation/configstore.git"
CONFIGSTORE_BRANCH=master

 

PIPELINE_REPO="http://$USER@stashblue.ms.com/atlassian-stash/scm/cloud_automation/subscriptions-pipeline.git"
ANSIBLE_COMMON_REPO="http://S$USER@stashblue.ms.com/atlassian-stash/scm/cloud_automation/ansible-common.git"
ANSIBLE_COMMON_VER=v0.1.6

# azurerm_provider version 2.57.8
CONTAINER_VERSION=2021.04.30-1

usage()
{
    [ $# -ge 1] && err " $1"
    USAGE=" Usage: deploy.sh -f <config file> [-a <action | plan,apply,destroy>] [-u perform upgrade]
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
    *) usage;;
    esac
done

# [ -f "$CONFIG_FILE" ] || usage “Config File Required"

# Default action for terraform
[ -z "$ACTION" ] && ACTION=plan

# Temporary Build Directory
[ -z "$BUILDDIR" ] && BUILDDIR="/var/tmp/$USER-subs-pipeline-$$/.build"

# Ansible Playbook expects puts renders tf plans and puts statefile in a tf directory under workdir
[ -d "$BUILDDIR/tf" ] || mkdir -p "$BUILDDIR/tf"
[ -d "$BUILDDIR/log" ] || mkdir -p "$BUILDDIR/log"
[ -d "$BUILDDIR/atmp" ] || mkdir -p "$BUILDDIR/atmp" # Temporary
[ -d "$BUILDDIR/binary_modules" ] || mkdir -p "$BUILDDIR/binary_modules"
[ -d "$BUILDDIR/ansible-common" ] || mkdir -p "$BUILDDIR/ansible-common"
[ -d "$BUILDDIR/configstore" ] || mkdir -p "$BUILDDIR/configstore"
[ -d "$BUILDDIR/subscriptions-pipeline" ] || mkdir -p "$BUILDDIR/subscriptions-pipeline"

# Build and copy the binaries to the ANSIBLE_LIBRARY dir
./build.sh "$BUILDDIR/binary_modules"

echo "Getting Ansible Common Modules"
git clone -b $ANSIBLE_COMMON_VER -c advice.detachedHead=false --single-branch $ANSIBLE_COMMON_REPO "$BUILDDIR/ansible-common" --quiet

echo "Getting Policy Profiles & Segdom Config from $CONFIGSTORE_REPO branch $CONFIGSTORE_BRANCH"
git clone -b $CONFIGSTORE_BRANCH --single-branch $CONFIGSTORE_REPO "$BUILDDIR/configstore" --quiet

# TODO: Test
# CONFIG_FILE=$CONFIG_FILE_NAME
CONFIG_FILE="$BUILDDIR/configstore/segdom/$CONFIG_FILE_NAME"
[ -f "$CONFIG_FILE" ] || CONFIG_FILE="$BUILDDIR/configstore/segdom/msdev/$CONFIG_FILE_MAME" #check under msdev
[ -f "$CONFIG_FILE" ] || usage "Config File Name Invalid, Please use the name like isg-dev-genpop.json and not the local path to the file"

# Perform Schema validation
$BUILDDIR/binary_modules/gojsonschema -schema $BUILDDIR/configstore/schema/segdom.json -definition $BUILDDIR/configstore/schema/definitions.json $CONFIG_FILE

if [ $? -eq 0]
then
    success "$CONFIG_FILE schema validation passed"
else
    err "$CONFIG_FILE schema validation failed. Exiting" >&2
    exit 1
fi

# Get the pipeline version
[ -z "$PIPELINE_VERSION" ] && PIPELINE_VERSION=`jq -r '.pipeline_version' $CONFIG_FILE`
[[ "$PIPELINE_VERSION" == null ]] && usage "missing pipeline_version in config file"

#7T0D0: Check the tenant from the config or use msdev default
TENANT=`jq -r '.tenant' $CONFIG_FILE`
[[ "$TENANT" == null ]] && TENANT="msad"

SEGDOM_NAME=`jq -r '.segdom_name' $CONFIG_FILE`
[[ "$SEGDOM_NAME" == null ]] && usage "missing segdom name in config file"

POLICY_PROFILES=`jq -r '.policy_profiles[]' $CONFIG_FILE`
[[ "$POLICY_PROFILES" == null ]] && usage "missing policy_profiles in config file"

 
echo "Pipeline version:" $PIPELINE_VERSION
if [ $PIPELINE_VERSION == "local" ];then
    warn "Using local code"
    CODE_DIR=$ (pwd)
# rsync -ar --exclude=".git" . "$BUILDDIR/subscriptions-pipeline/"
else
    git clone -c advice.detachedHead=false -b $PIPELINE_VERSION --single-branch $PIPELINE_REPO "SBUILDDIR/subscriptions-pipeline" --quiet
    git_status=$?
    if [ $git_status -ne 0 ]
    then
        err "$PIPELINE_VERSION does not exist. Exiting..."
        exit $git_status
    fi
    CODE_DIR=$BUILDDIR/subscriptions-pipeline
fi

 
echo "Policy Profiles from config:" $POLICY_PROFILES

#echo $POLICY_PROFILES
PROFILE_TO_LOAD=""
for profile in $POLICY_PROFILES; do
    [ -r $BUILDDIR/configstore/policy_profile/$profile.json ] && PROFILE_TO_LOAD+=" -e @$BUILDDIR/configstore/policy_profile/$profile. json"
    [ -r $BUILDDIR/configstore/policy_profile/$profile.yml ] && PROFILE_TO_LOAD+=" -e @$BUILDDIR/configstore/policy_profile/$profile.yml"
done


STATE_DIR="$STATEFILEDIR_ROOT_DEV/state-archive/segdom/$TENANT/$SEGDOM_NAME"
[ -d "$STATE_DIR" ] || mkdir -m 2770 -p "$STATE_DIR"
rsync -ar --include="*.tfstate" --exclude="*" "$STATE_DIR/" "$BUILDDIR/tf/"

# Create Log folder on network share
LOG_DIR="$STATE_DIR/log_$(date +%Y%m%d%H%M%S )"
[ -d "$LOG_DIR" ] || mkdir -m 2770 -p "$LOG_DIR"

# Make the config available inside the container
cp $CONFIG_FILE $BUILDDIR/config.json

# Validate KRBSCCNAME, This is needed for priv accounts
if [ -z ${KRBSCCNAME} ]; then
    KRBSCCNAME="FILE:/tmp/krb5cc_$UID"
    KRBSCACHE="/tmp/krb5cc_$UID"
else
    KRBSCACHE=${KRB5CCNAME#FILE:}
fi

# Check for CINITCCNAME else
if [ -z ${CINITCCNAME} ]; then
    export CINITCCNAME=`/ms/dist/sec/PROJ/cinit/prod/bin/cinit.py`
    export DOCKER_TLS_VERIFY=1
    export DOCKER_HOST="tcp://$HOSTNAME:2376"
    export DOCKER_CERT_PATH="$CINITCCNAME"
fi

echo "Pre-define Environment variables"
ENV=" \
    -e KRB5CCNAME=$KRB5CCNAME \
    -e USER=$USER \
    -e https_proxy=webproxy-cloud-forwarder.ms.com:8888 \
    -e http_proxy=webproxy-cloud-forwarder.ms.com:8889 \
    -e NO_PROXY=ms.com \
    -e REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-bundle.crt \
    -e ANSIBLE_LIBRARY=$BUILDDIR/binary_modules:$BUILDDIR/ansible-common/library \
    -e PATH=$PATH:/usr/local/bin/ "

VOLUME=" \
    --volume /etc/nsswitch.conf:/etc/nsswitch.conf \
    --volume /var/db:/var/db \
    --volume /etc/krb5.conf:/etc/krb5.conf \
    --volume $KRB5CACHE:$KRB5CACHE \
    --volume $BUILDDIR:$BUILDDIR:rw \
    --volume $BUILDDIR/log: /var/tmp/log:rw \
    --volume $BUILDDIR/atmp:/var/tmp/ansible-$USER:rw \
    --volume $CODE_DIR:/workdir/"

docker run \
    --user $(id -u):$(id -g) \
    --cap-drop NET_BIND_SERVICE \
    --cap-drop SETUID \
    --cap-drop SETGID \
    --security-opt=no-new-privileges \
    --rm --network host \
    $VOLUME \
    --workdir /workdir \
    $EMV \
    --name $USER-subscription-toolkit \
    cloud/automation-toolkit: $CONTAINER_VERSION \
    ansible-playbook main.yml -e "@$CONFIG_FILE" $PROFILE_TO_LOAD -e "workdir=$BUILDDIR" -e "tf_action=$ACTION" -e "tf_upgrade=$UPGRADE"

#grab the result of the ansible playbook run (DA TODO: is there a better way to figure out if the deployment was successful?)
DEPLOYMENT_RES=$?
echo “Result of ansible playbook: $DEPLOYMENT_RES”

if [[ "$ACTION" "apply" || "$ACTION" == "destroy" ]];then
    rsync -avr --no-group --no-perms --include="*.tf*" --exclude="*" "$BUILDDIR/tf/" "$STATE_DIR/"
    success "State Files and terraform files are copied to $STATE_DIR"
    echo "Pipeline applied on: `date`" > $STATE_DIR/version.txt
    echo "Pipeline: $PIPELINE_VERSION" >> $STATE_DIR/version.txt
    echo "Ansible-common: $ANSIBLE_COMMON_VER" >> $STATE_DIR/version.txt
    success "Updated version.txt on $STATE_DIR/version.txt"
fi

cp $BUILDDIR/config.json $LOG_DIR
echo "config.json copied to $LOG_DIR"
cp $BUILDDIR/log/* $LOG_DIR
echo "logs copied to $LOG_DIR"

echo "Log files can be found at $BUILDDIR/log"
echo "Terraform files can be found at $BUILDDIR/tf"

#Metadata upload block
# Sync Metadata only on successfuly Subscription Run
if [ $ACTION == 'apply' ] && [ $DEPLOYMENT_RES -eq 0 ]; then
    echo "uploading metadata to NAS share"
    rsync -avr --no-group --no-perms --include="*.json" --exclude="*" "$BUILDDIR/tf/" "$STATE_DIR/"
    echo "Subscriptions json files are copied to $STATE_DIR"

    FILE=$BUILDDIR/tf/$SEGDOM_NAME.json
    if [[ -f "$FILE" ]]; then
        echo "uploading pipeline metadata to cloud metadata"
        export PATH=/ms/dist/cloud/PROJ/azure/2020.08.20-1/bin:$PATH
        METADATA_STORE="/v/region/na/appl1/cloud/tfstate/data/dev/metadatastore"

        CONFIG_ENV="jq -r '.discriminators.env' $CONFIG_FILE"
        [[ "SCONFIG_ENV" == null ]] && usage "missing env in config file"
        if [[ "$CONFIG_ENV" == "uat" || "SCONFIG_ENV" == "prod" ]];then
            CONFIG_ENV="prod"
        else
            CONFIG_ENV="nonprod"
        fi

        if [[ "$TEMANT" == msdev ]];then
            UUID=`jq -r '.ms_tenants.msdev.uuid' defaults/main.json`
            STORAGE_ACCOUNT="723721lzmetadatadevuse2"
            USERNAME=`jq -r '.spn.app_id' $METADATA_STORE/msdev/72372_lz-metadata-dev.json`
            STORAGE_SUB=`jq -r '.subscription_id' $METADATA_STORE/msdev/72372_lz-metadata-dev.json`
            KEY_NAME=`jq -r '.spn.vault_key' $METADATA_STORE/msdev/72372_lz-metadata-dev.json`
            NAMESPACE=`jq -r '.spn.vault_ns' $METADATA_STORE/msdev/72372_1lz-metadata-dev.json`
        else
            UUID=`jq -r '.ms_tenants.msad.uuid' defaults/main.json`
            STORAGE_ACCOUNT="723721zmetaproduse2"
            USERNAME=`jq -r '.spn.app_id' $METADATA_STORE/msad/72372_1z-metadata-prod.json`
            STORAGE_SUB=`jq -r '.subscription_id' $METADATA_STORE/msad/72372_lz-metadata-prod.json`
            KEY_NAME=`jq -r '.spn.vault_key' $METADATA_STORE/msad/72372_lz-metadata-prod. json`
            NAMESPACE=`jq -r '.spn.vault_ns' $METADATA_STORE/msad/72372_lz-metadata-prod.json`
        fi


        PASSWORD=`curl -s -u: --negotiate "https://scv-prod.ms.com/rest-json/TellKey?namespace=$NAMESPACE&keyname=$KEY_NAME" | jq -r '.data'`
        az login --service-principal --username $USERNAME --tenant SUUID --password $PASSWORD --allow-no-subscriptions
        az storage blob upload -c segdom -f $FILE --name $SEGDOM_NAME.json --account-name $STORAGE_ACCOUNT --subscription $STORAGE_SUB
    else
        err "$FILE was not created. See TF errors"
    fi
fi

#if it was an apply and we've had a successful deployment, then the BDD tests should be run
if [[ "$ACTION" == "apply" && "$DEPLOYMENT_RES" == 0 ]];then
    echo
    echo "S##tH###2"
    echo "Deployment completed successfully. It is recommended that BDD tests are now run to verify the deployment."
    echo "Do you wish to execute the tests now? Please mote that this could raise alerts so please advise on-call that this activity is occurring."
    echo "Type 'yes' to run the tests, anything else to skip:"
    read response

    if [[ "$response" == "yes" ]]; then
        echo "Running tests ..."

        #get the full path to the config file to avoid any issues with the directory change (e.g. take care of things like "../configstore/../<config>.json")
        RP_CONFIG_FILE=`realpath $CONFIG_FILE`

        # switch to the test dir as the test_all_subs script calls other scripts locally
        pushd test
        ./test_all_subs.sh -q -f $RP_CONFIG_FILE
        popd
    else
        warn "Skipping tests. Please run these manually when eppropriate."
    fi
fi

OVERALL_EXIT_CODE=$?

# Make sure exit code reflects correct status:
# If the docker exit code is non-zero, return this, as it indicates the deployment has failed somewhere
if [ $DEPLOYMENT_RES -gt 0 ]; then
    err "An error was encountered in the build process. See $BUILDDIR/log for more details."
    exit $DEPLOYMENT_RES
else
# otherwise just return the overall/latest (apart from this!) exit code
    exit $OVERALL_EXIT_CODE
fi

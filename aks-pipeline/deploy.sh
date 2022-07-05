#!/usr/bin/bash
BASEDIR=$(dirname $(realpath -s $0))

NC='\33[0m' # No Color
err(){
    local red='\033[0;31m'
    echo -e "$red$1$NC"
}
warn(){
    local yellow='\033[1;33m'
    echo -e "$yellow$1$NC"
}

usage()
{
    [ $# -ge 1] && err " $1"
    USAGE=" Usage: deploy.sh -f <config file> [-a <action | plan,apply,destroy>]
    "
    err "$USAGE"
        exit 1
}

while getopts "f:a:" arg
do
    case "${arg}" in
    f) CONFIG_FILE="$OPTARG";;
    a) ACTION="$OPTARG";;
    *) usage ;;
    esac
done

[ -f "$CONFIG_FILE" ] || usage "Config File Required"

# Default action for terraform
[ -z "$ACTION" ] && ACTION=plan

# Temporary Build Directory
[ -z "SBUILDDIR" ] && BUILDDIR="/var/tmp/$USER-aks-pipeline-$$/.build"

# Ansible Playbook expects puts renders tf plans and puts statefile in a tf directory under workdir
[ -d "$BUILDDIR/tf" ] || mkdir -p "$BUILDDIR/tf"
[ -d "$BUILDDIR/1og" ] || mkdir -p "$BUILDDIR/1og"

# Reyne
STATE_DIR=" /ms/dist/3rd/PROJ/jq/1.3/common/jq -r '.tf_state_dir' $CONFIG_FILE"
[[ "$STATE_DIR" == null ]] && usage "missing tf_state_dir parameter in config file"
mkdir -p $STATE_DIR

# Copy the state file into
rsync -ar --include="*.tfstate" --exclude="*" "$STATE_DIR/" "$BUILDDIR/tf/"

cp $CONFIG_FILE $BUILDDIR/config.json

# Check for CINITCCNAME else
if [ -z ${CINITCCNAME} ]; then
    export CINITCCNAME="/ms/dist/sec/PROJ/cinit/prod/bin/cinit.py"
    export DOCKER_TLS_VERIFY=1
    export DOCKER_HOST="tcp://$HOSTNAME:2376"
    export DOCKER_CERT_PATH="$CINITCCNAME"
fi

docker run \
    --user $(id -u):$(id -g) \
    --cap-drop NET_BIND_SERVICE \
    --cap-drop SETUID \
    --cap-drop SETGID \
    --security-opt=no-new-privileges \
    --rm --network host \
    --volume fetc/nsswitch.conf: /etc/nsswitch.conf \
    --volume /var/db:/var/db \
    --volume fetc/krb5S.conf:/etc/krb5.conf \
    --volume /tmp/krbScc_$UID:/tmp/krbScc_$UID \
    --volume $BUILDDIR:$BUILDDIR:rw \
    --volume $BUILDDIR/log:/var/tmp/log:rw \
    --volume ${BASEDIR}:/workdir/ \
    --workdir /workdir \
    --env "USER=$USER" \
    --name $USER-aks-toolkit-$$ \
    cloud/automation-toolkit:2020.16.20-2 \
    ansible-playbook main.yml -e "@$BUILDDIR/config.json" -e "tf_action=$ACTION" -e "workdir=$BUILDDIR"

RC=$?
echo "Ansible playbook exited with RC: $RC"
if [ "$ACTION" == "apply" ] || [ "$ACTION" == "destroy" ];then
    rsync -avr --no-group --no-perms --include="*.tf*" --include="*.json*" --exclude="*" "$BUILDDIR/tf/" "$STATE_DIR/"
fi

echo "Log files can be found at $BUILDDIR/log"

exit $RC
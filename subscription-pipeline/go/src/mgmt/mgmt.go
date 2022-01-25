package main

import(
	"context"
	"encoding/json"
	"fmt"
	"io/ioutil"
	"os"
	"strings"

	"/home/ubuntu/ms/subscription-pipeline/go/src/azureauth"
	"/home/ubuntu/ms/subscription-pipeline/go/src/goansible"

	"github.com/Azure/azure-sdk-for-go/services/preview/resources/mgmt/2018-03-01-preview/managementgroups"
	log "github.com/sirupsen/logrus"
)

const logFile = "/var/tmp/log/mgmt.log"

type Mgmt struct {
	goansible.GoAnsible
	azureauth.AzureAuth
}

type moduleArgs struct {
	Name				string
	ClientID			string
	ClientSecret		string
	TenantID			string
	Environment			string
	ParentID			string
	Subscriptions 		[]string
}

func (mgmt Mgmt) CreateManagementGroup(args moduleArgs) (mgmtGroup string, err error) {
	log.Info("Entered Function CreateManagementGroup")

	mgmtclient := managementgroups.NewClient()
	mgmtclient.Authorizer, err = mgmt.GetAuthorizer(args.TenantID, args.ClientID, args.ClientSecret, args.Environment)
	if err != nil {
		return mgmtGroup, err
	}

	name := args.Name
	mType := "/providers/Microsoft.Management/managementGroups"
	mgmtfullID := mType + "/" + name
	mParent := mType + "/" + args.ParentID
	mgmtreq := managementgroups.CreateManagementGroupRequest{
		ID:		&mgmtfullID,
		Type:	&mType,
		Name:	&name,
		CreateManagementGroupProperties: &managementgroups.CreateManagementGroupProperties{
			TenantID:	&args.TenantID,
			DisplayName:&name,
			Details: &.managementgroups.CreateManagementGroupDetails{
				Parent: &managementgroups.CreateParentGroupInfo{
					ID: &mParent,
				},
			},
		},
	}
	log.Debug("Calling the CreateOrUpdate Client")

	ctx := context.Background()
	future, err := mgmtclient.CreateOrUpdate(ctx, name, mgmtreq, "no-cache")

	if err != nil {
		return mgmtGroup, err
	}

	log.Info("Request to Create Management Group Client Sent")
	err = future.WaitForCompletionRef(ctx, mgmtclient.Client )
	if err != nil {
		return mgmtGroup, err
	}

	log.Info("Management Group Request for " + mgmtfullID + future.Status())
	res, err = future.Result(mgmtclient)

	if !res.IsHTTPStatus(200) {
		log.Error("Error while Creating Management Group, Status: " + res.Status)
	}
	log.Debug(res.Value)
	mgmtGroup = mgmtfullID
	return
}


func (mgmt Mgmt) attachSubscriptions(args moduleArgs) (err error) {
	
	log.Info("Entered Function AttachSubscription")

	mgmtsubclient := managementgroups.NewSubscriptionsClient()
	mgmtsubclient.Authorizer, err = mgmt.GetAuthorizer(args.TenantID, args.ClientID, args.ClientSecret, args.Environment)
	if err != nil {
		log.Error(fmt.Sprintf("unable to get authorizer: %v", err))
		return err
	}

	for _, sub := range args.Subscriptions{
		response, err := mgmtsubclient.Create(context.Background(), args.Name, strings.Replace(sub, "/subscriptions/", "",-1),"no-cache")
		if err != nil {
			log.Error(fmt.Sprintf("unable to attach subscription to management group: %v", err))
			return err
		}
		defer response.Body.Close()
		if !response.IsHTTPStatus(204) {
			body, err := ioutil.ReadAll(response.Body)
			if err != nil {
				return fmt.Errorf("Error while reading http response: %v", err)
			}
			return fmt.Errorf("Error while Attaching Management Group to Subscription, status code: %v\n Http response: %v", response.Status, string(body))
		}
	}

	log.Info("Successfully attached the subscriptions to management group")
	return
}

func (Mgmt) validateArgs(args moduleArgs) error {
	if args.Name == "" ||  args.ClientID =="" || args.ClientSecret == "" || args.TenantID == "" {
		return fmt.Errorf("Required Arguments are not set, Required Parameters: Name, ClientID, ClientSecret, TenantID, ParentID")
	}
	log.Info("Mangement Group Name" + args.Name)
	log.Info(args.ClientID)
	log.Info(args.TenantID)

	return nil
}

func main() {
	var m Mgmt = Mgmt{}

	log.SetFormatter(&log.TextFormatter{
		DisableColors: false,
		FullTimestamp: true,
	})
	log.SetLevel(log.DebugLevel) // InfoLevel

	file , err := os.OpenFile(logFile, os.O_APPEND|os.O_WRONLY|os.O_CREATE, 0755)
	if err != nil {
		log.Fatal(err)
	}
	log.SetOutput(file)
	defer file.Close()

	var response goansible.Response
	var args moduleArgs

	if len(os.Args) != 2{
		response.Msg = "No argument file provided"
		m.FailJSON(response)
	}

	argsFile := os.Args[1]

	text, err := ioutil.ReadFile(argsFile)
	if err != nil {
		response.Msg = "Could not read configuration file: " + argsFile
		m.FailJSON(response)
	}

	err = json.Unmarshal(text, &args)
	if err != nil {
		response.Msg = "Configuration file not vaild JSON: " + argsFile 
		m.FailJSON(response)
	}

	err = m.validateArgs(args)
	if err != nil {
		response.Msg = err.Error()
		m.FailJSON(response)
	}

	mgmt, err := m.CreateManagementGroup(args)
	if err != nil {
		log.Error(err)
		response.Msg = "Error Creating Management Group " + err.Error()
		m.FailJSON(response)
	}
	log.Info("Successfully Create the subscriptions to management group" + mgmt )

	err = m.attachSubscriptions(args)
	if err != nil {
		log.Error(err)
		response.Msg = "Error Associating Subscriptions" + err.Error()
		m.FailJSON(response)
	}

	response.Msg = mgmt
	response.Changed = true
	response.Failed = false
	m.ExitJSON(response)
}
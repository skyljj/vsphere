package main

import(
	"context"
	"encoding/json"
	"fmt"
	"io/ioutil"
	"os"

	"/home/ubuntu/ms/subscription-pipeline/go/src/azureauth"
	"/home/ubuntu/ms/subscription-pipeline/go/src/goansible"

	"github.com/Azure/azure-sdk-for-go/services/preview/subscription/mgmt/2018-03-01-preview/subscription"
	log "github.com/sirupsen/logrus"
)

const logFile = "/var/tmp/log/subscriptions.log"

type Subscription struct {
	goansible.GoAnsible
	azureauth.AzureAuth
}

type moduleArgs struct {
	Name				string
	Owners				[]string
	EAAccount			string
	ClientID			string
	ClientSecret		string
	TenantID			string
	Environment			string
}

func (s Subscription) checkifSubscriptionExits(moduleargs moduleArgs) (result string, err error) {
	log.Info("Entered Function checkifSubscriptionExits")
	subclient := subscription.NewSubscriptionClient()
	subclient.Authorizer, err = s.GetAuthorizer(moduleargs.TenantID, moduleargs.ClientID, moduleargs.ClientSecret, moduleargs.Environment)

	ctx := context.Background()
	res, err := subclient.ListComplete(ctx)
	if err != nil {
		log.Error(fmt.Sprintf("Unable to list subscriptions: %v", err))
		return result, err
	}

	for res.NotDone() {
		m := res.Value()
		if m.State == subscription.Enabled {
			if *m.DisplayName == moduleargs.Name {
				log.Info(fmt.Sprintf("Subscription Already Exists:" + "/subscriptions/" + *m.SubscriptionID ))
				result = "/subscriptions/" + *m.SubscriptionID
				return
			}
		}
		res.NextWithContext(ctx)
	}
	result = ""
	return
}


func (s Subscription) createSubscription(moduleargs moduleArgs) (result string, err error) {
	
	owners := []subscription.AdPrincipal{}
	for _, obj := range moduleargs.Owners {
		owners = append(owners, subscription.AdPrincipal{&obj})
	}

	subclient := subscription.NewFactoryClient()
	subclient.Authorizer, err = s.GetAuthorizer(moduleargs.TenantID, moduleargs.ClientID, moduleargs.ClientSecret, moduleargs.Environment)
	subparam := subscription.CreationParameters {
		DisplayName: &moduleargs.Name,
		Owners:		 &owners,
		OfferType:	 subscription.MSAZR0017P,
	}

	log.Info("Sending request to create Subscription")
	subFuture, err := subclient.CreateSubscriptionInEnrollmentAccount(context.Background(),moduleargs.EAAccount, subparam )
	if err != nil {
		log.Error(err)
		log.Error(subFuture.Status())
		log.Error(subFuture.Response())

		return result, err
	}

	log.Info("Create Subscription request Sent")
	err = subFuture.WaitForCompletionRef(context.Background(), subclient.Client )
	if err != nil {
		return result, err
	}

	log.Info("Subscription Creation status: " + subFuture.Status())
	res, err = subFuture.Result(subclient)
	if err != nil {
		return result, err
	}

	result = *res.SubscriptionLink
	return

}

func (s Subscription) validateArgs(moduleargs moduleArgs) error {
	if moduleargs.Name == "" || moduleargs.EAAccount == "" || moduleargs.ClientID =="" || moduleargs.ClientSecret == "" || moduleargs.TenantID == "" {
		return fmt.Errorf("Required Arguments are not set, Required Parameters: Name, Owners []string, EAAccount, ClientID, ClientSecret, TenantID")
	}
	log.Info(moduleargs.EAAccount)
	log.Info(moduleargs.ClientID)
	log.Info(moduleargs.TenantID)

	return nil
}

func main() {
	var s Subscription = Subscription{}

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
	var moduleArgs moduleArgs

	if len(os.Args) != 2{
		response.Msg = "No argument file provided"
		s.FailJSON(response)
	}

	argsFile := os.Args[1]

	text, err := ioutil.ReadFile(argsFile)
	if err != nil {
		response.Msg = "Could not read configuration file: " + argsFile
		s.FailJSON(response)
	}

	err = json.Unmarshal(text, &moduleArgs)
	if err != nil {
		response.Msg = "Configuration file not vaild JSON: " + argsFile + string(text)
		s.FailJSON(response)
	}

	err = s.validateArgs(text, &moduleArgs)
	if err != nil {
		response.Msg = err.Error()
		s.FailJSON(response)
	}

	res, err := s.checkifSubscriptionExits(moduleArgs)
	if err != nil {
		response.Msg = "Error Querying Subscriptions " + err.Error()
		s.FailJSON(response)
	}

	if res != "" {
		response.Msg = res
		response.Changed = false
		response.Failed = false
		s.ExitJSON(response)
	}

	res, err = s.createSubscription(moduleArgs)
	if err != nil {
		response.Msg = "Error Creating Subscriptions " + err.Error()
		s.FailJSON(response)
	}

	response.Msg = res
	response.Changed = true
	response.Failed = false
	s.ExitJSON(response)
}
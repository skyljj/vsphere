package azureauth

import (
	"os"
	"github.com/Azure/go-autorest/autorest"
	"github.com/Azure/go-autorest/autorest/azure/auth"
)

type AzAuth interface {
	GetAuthorizer(string, string, string, string) (autorest.Authorizer, error)
}

type AzureAuth struct{}

func (AzureAuth) GetAuthorizer(tenantID string, clientID string, clientSecret string, environment string) (autorest.Authorizer, error) {
	os.Setenv("AZURE_TENANT_ID",tenantID)
	os.Setenv("AZURE_CLIENT_ID",clientID)
	os.Setenv("AZURE_CLIENT_SECRET",clientSecret)
	os.Setenv("AZURE_ENVIRONMENT",environment)
	authorizer, err := auth.NewAuthorizerFromEnvironment()
	if err != nil {
		return authorizer, err
	}
	return authorizer, err
}
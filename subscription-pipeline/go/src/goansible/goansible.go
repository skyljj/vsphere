package goansible

import (
	"encoding/json"
	"fmt"
	"os"
)

type Ansible interface {
	ExitJSON(Response)
	FailJSON(Response)
}

type Response struct{
	Msg     string `json:"msg"`
	Changed bool   `json:"changed"`
	Failed  bool   `json:"failed"`
}

type GoAnsible struct {
}

func (g GoAnsible) ExitJSON(responseBody Response) {
	g.returnResponse(responseBody)
}

func (g GoAnsible) FailJSON(responseBody Response) {
	responseBody.Failed = true
	g.returnResponse(responseBody)
}

func (GoAnsible) returnResponse(responseBody Response) {
	var response []byte
	var err error
	response, err = json.Marshal(responseBody)
	if err != nil {
		response,_ = json.Marshal(Response{Msg: "Invalid response object"})
	}
	fmt.Println(string(response))
	if responseBody.Failed {
		os.Exit(1)
	} else {
		os.Exit(0)
	}
}
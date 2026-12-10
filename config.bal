import corporate_onboarding_poc.plm;

configurable string plmUrl = "http://localhost:9093";
configurable int servicePort = 9080;

final plm:Client plmClient = check new (serviceUrl = plmUrl);
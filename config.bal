import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;

configurable string plmUrl = "http://localhost:9093";
configurable string docServicesUrl = "http://localhost:9095";
configurable string partyRefUrl = "http://localhost:9094";
configurable int servicePort = 9080;

final plm:Client plmClient = check new (serviceUrl = plmUrl);
final docservices:Client docServicesClient = check new (serviceUrl = docServicesUrl);
final partyref:Client partyRefClient = check new (serviceUrl = partyRefUrl);
import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;

configurable string plmUrl = "http://localhost:9093";
configurable string docServicesUrl = "http://localhost:9095";
configurable string partyRefUrl = "http://localhost:9094";
configurable string legalEntityUrl = "http://localhost:9093";
configurable int servicePort = 9080;

final plm:Client plmClient = check new (serviceUrl = plmUrl);
final docservices:Client docServicesClient = check new (serviceUrl = docServicesUrl);
final partyref:Client partyRefClient = check new (serviceUrl = partyRefUrl);
final legalentity:Client legalEntityClient = check new (serviceUrl = legalEntityUrl);
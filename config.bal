import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.legalcompliance;

configurable string plmUrl = "http://localhost:9093";
configurable string docServicesUrl = "http://localhost:9095";
configurable string partyRefUrl = "http://localhost:9094";
configurable string legalEntityUrl = "http://localhost:9093";
configurable string creditRatingUrl = "http://localhost:9097";
configurable string legalComplianceUrl = "http://localhost:9098";
configurable int servicePort = 9080;

# Bank policy: the lowest credit rating accepted in Step 8. Must be on the rating scale in mappings.bal.
configurable string minimumCreditRating = "BB";

# Checks policy values at startup, so a bad Config.toml stops the service before it takes any request.
#
# + return - an error naming the bad setting, or () if the configuration is valid
function init() returns error? {
    int|error rank = creditRatingRankOf(minimumCreditRating);
    if rank is error {
        return error("Invalid configuration for minimumCreditRating: " + rank.message());
    }
}

final plm:Client plmClient = check new (serviceUrl = plmUrl);
final docservices:Client docServicesClient = check new (serviceUrl = docServicesUrl);
final partyref:Client partyRefClient = check new (serviceUrl = partyRefUrl);
final legalentity:Client legalEntityClient = check new (serviceUrl = legalEntityUrl);
final creditrating:Client creditRatingClient = check new (serviceUrl = creditRatingUrl);
final legalcompliance:Client legalComplianceClient = check new (serviceUrl = legalComplianceUrl);
import corporate_onboarding_poc.plm;

# What the client sends to start onboarding.
#
# + corporateEntityName - Legal name of the corporate entity being onboarded
# + registrationNumber - Company registration number issued by the registration authority
# + entityType - Legal structure from the BIAN v14 list, for example "PrivateLimitedCompany"
# + jurisdictionOfIncorporation - Country or jurisdiction where the entity is incorporated
# + riskClassification - Customer risk level: "Standard", "Enhanced" or "High"
# + documentReferences - References to the documents submitted for verification
public type OnboardingRequest record {|
    string corporateEntityName;
    string registrationNumber;
    plm:Partylegalstructuretypevalues entityType;
    string jurisdictionOfIncorporation;
    string riskClassification;
    string[] documentReferences;
|};

# What we send back.
#
# + partyReference - Party reference assigned in Step 1, used by every later step
# + status - Final status of the onboarding workflow
# + relatedParties - Parties linked to the customer, found in Step 4 and checked in Step 6
# + dueDiligenceLevel - Due diligence level applied in Step 7: "CDD" or "EDD"
# + creditRating - Credit rating returned in Step 8, e.g. "BBB"
public type OnboardingResponse record {|
    string partyReference;
    string status;
    RelatedParty[] relatedParties;
    DueDiligenceLevel dueDiligenceLevel;
    string creditRating;
|};

# Due diligence level applied in Step 7: Customer Due Diligence or Enhanced Due Diligence.
public type DueDiligenceLevel "CDD"|"EDD";

# A party linked to the customer, found in Step 4.
public type RelatedParty record {|
    # Reference of the linked party
    string partyReference;
    # BIAN relationship type, e.g. PartyIsParentOfParty
    string relationship;
|};
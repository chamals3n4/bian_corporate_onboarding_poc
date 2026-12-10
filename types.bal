import corporate_onboarding_poc.plm;

# What the client sends to start onboarding.
public type OnboardingRequest record {|
    string corporateEntityName;
    string registrationNumber;
    plm:Partylegalstructuretypevalues entityType;   // BIAN list, e.g. "PrivateLimitedCompany"
    string jurisdictionOfIncorporation;
    string riskClassification;                       // "Standard" | "Enhanced" | "High"
    string[] documentReferences;
|};

# What we send back.
public type OnboardingResponse record {|
    string partyReference;
    string status;
|};
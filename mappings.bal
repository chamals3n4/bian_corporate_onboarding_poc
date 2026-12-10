import corporate_onboarding_poc.plm;

# Step 1: build the PartyRelationshipAdministrativePlan for PLM Initiate.
function mapToRegisterParty(OnboardingRequest req) returns plm:PartyRelationshipAdministrativePlan => {
    PartyReference: {
        PartyName: {Name: req.corporateEntityName},
        PartyType: "Organisation",
        PartyLegalStructureType: req.entityType,
        PartyIdentification: {
            PartyIdentificationType: "Registrationauthorityidentification",
            PartyIdentification: {IdentifierValue: req.registrationNumber}
        }
    },
    PartyLife\-cycleMaintenanceTaskType: "InitialOnboarding"
};

# Step 1 result: the party ID used by later steps.
# Assumption (open question in CLAUDE.md): v14 has no ID field, so we use CustomerReference.PartyReference.
function extractPartyId(plm:PartyRelationshipAdministrativePlan result) returns string|error {
    string? id = result.CustomerReference?.PartyReference;
    if id is () || id == "" {
        return error("no CustomerReference.PartyReference in response");
    }
    return id;
}
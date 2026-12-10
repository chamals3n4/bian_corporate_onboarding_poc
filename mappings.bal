import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;

# Step 1: build the PartyRelationshipAdministrativePlan for PLM Initiate.
#
# + req - the onboarding request from the client
# + return - the BIAN PartyRelationshipAdministrativePlan to send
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
#
# + result - the PLM Initiate reply
# + return - the party ID, or an error if the reply has none
function extractPartyId(plm:PartyRelationshipAdministrativePlan result) returns string|error {
    string? id = result.CustomerReference?.PartyReference;
    if id is () || id == "" {
        return error("no CustomerReference.PartyReference in response");
    }
    return id;
}

# Step 3: build one document verification procedure for DocumentServices Initiate.
#
# + partyId - party reference from Step 1
# + documentRef - one submitted document reference
# + return - the BIAN DocumentServiceProcedure to send
function mapToVerifyDocument(string partyId, string documentRef) returns docservices:DocumentServiceProcedure => {
    DocumentServiceProcedureCustomerReference: {PartyReference: partyId},
    DocumentServiceProcedureDocumentReference: {
        DocumentIdentification: {IdentifierValue: documentRef}
    },
    DocumentServiceProcedureDocumentServiceReference: {
        DocumentServiceType: "DocumentVerification"
    }
};

# Step 3 result: did the document pass verification?
# Assumption (open question): BIAN v14 has no outcome list, so "Verified" means pass.
#
# + result - the DocumentServices reply
# + return - true only if the outcome is "Verified"
function isDocumentVerified(docservices:DocumentServiceProcedure result) returns boolean {
    string? outcome = result.DocumentServiceProcedureDocumentServiceReference?.DocumentServiceOutcome;
    return outcome is string && outcome.toLowerAscii() == "verified";
}
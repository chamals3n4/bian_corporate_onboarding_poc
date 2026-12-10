import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;

# Step 1: BIAN Party Lifecycle Management - Initiate.
#
# + payload - the party registration request
# + return - the BIAN reply, or an error
function registerParty(plm:PartyRelationshipAdministrativePlan payload)
        returns plm:PartyRelationshipAdministrativePlan|error {
    return plmClient->/PartyLifecycleManagement/Initiate.post(payload);
}

# Step 3: BIAN Document Services - Initiate (document verification).
#
# + payload - the verification procedure for one document
# + return - the BIAN reply, or an error
function verifyDocument(docservices:DocumentServiceProcedure payload)
        returns docservices:DocumentServiceProcedure|error {
    return docServicesClient->/DocumentServices/Initiate.post(payload);
}

# Step 2: BIAN Party Lifecycle Management - Retrieve Qualification.
#
# + partyId - party reference from Step 1
# + qualificationId - which check routine to read
# + return - the qualification record, or an error
function retrieveQualification(string partyId, string qualificationId) returns plm:Qualification|error {
    return plmClient->/PartyLifecycleManagement/[partyId]/Qualification/[qualificationId]/Retrieve();
}
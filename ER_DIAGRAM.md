# Entity-Relationship (ER) Diagram - Health Connect

## 📊 Complete ER Diagram

```mermaid
erDiagram
    ACCOUNTS ||--o{ PATIENTS : "manages"
    ACCOUNTS ||--o{ DOCTORS : "employs"
    ACCOUNTS ||--o{ HOSPITALS : "operates"
    
    PATIENTS ||--o{ APPOINTMENTS : "books"
    PATIENTS ||--o{ RADIOLOGY_BOOKINGS : "requests"
    PATIENTS ||--o{ TREATMENTS : "receives"
    PATIENTS ||--o{ TREATMENT_PLANS : "receives"
    PATIENTS ||--o{ MEDICAL_RECORDS : "has"
    
    DOCTORS ||--o{ APPOINTMENTS : "attends"
    DOCTORS ||--o{ TREATMENTS : "prescribes"
    DOCTORS ||--o{ TREATMENT_PLANS : "creates"
    DOCTORS ||--o{ SCHEDULES : "configures"
    
    HOSPITALS ||--o{ DOCTORS : "employs"
    HOSPITALS ||--o{ APPOINTMENTS : "hosts"
    HOSPITALS ||--o{ RADIOLOGY_BOOKINGS : "provides"
    HOSPITALS ||--o{ RADIOLOGY_SCHEDULES : "configures"
    
    APPOINTMENTS }|--|| DOCTORS : "with"
    APPOINTMENTS }|--|| PATIENTS : "for"
    APPOINTMENTS }|--|| HOSPITALS : "at"
    
    RADIOLOGY_BOOKINGS }|--|| PATIENTS : "for"
    RADIOLOGY_BOOKINGS }|--|| HOSPITALS : "at"
    
    TREATMENTS }|--|| PATIENTS : "for"
    TREATMENTS }|--|| DOCTORS : "by"
    TREATMENTS }|--|| HOSPITALS : "at"
    
    TREATMENT_PLANS }|--|| PATIENTS : "for"
    TREATMENT_PLANS }|--|| DOCTORS : "created by"
    
    SCHEDULES }|--|| DOCTORS : "belongs to"
    
    RADIOLOGY_SCHEDULES }|--|| HOSPITALS : "belongs to"

    ACCOUNTS {
        string docId PK
        string role "patient/hospital/admin/doctor"
        string hospitalName
        string name
        string email
        string phone
        string location
        string address
        string status "active/inactive/pending"
        string[] availableScans
        timestamp createdAt
        timestamp updatedAt
    }

    PATIENTS {
        string patientId PK
        string name
        string email
        string phone
        string age
        string gender
        string bloodGroup
        string hospitalId FK
        string medicalHistory
        timestamp createdAt
    }

    DOCTORS {
        string docId PK
        string name
        string email
        string phone
        string specialization
        string experience
        string consultationFee
        string hospitalId FK
        string status "active/inactive"
        object schedule "day-wise slots"
        timestamp createdAt
    }

    HOSPITALS {
        string hospitalId PK
        string name
        string location
        string address
        string phone
        string email
        string[] availableScans
        string status "active/inactive"
        object radiologySchedule
        timestamp createdAt
    }

    APPOINTMENTS {
        string docId PK
        string patientId FK
        string doctorId FK
        string doctorName
        string hospitalId FK
        string hospitalName
        string specialization
        timestamp appointmentDate
        string appointmentTime
        string status "scheduled/completed/cancelled"
        double consultationFee
        string paymentStatus "pending/paid"
        string notes
        timestamp createdAt
    }

    RADIOLOGY_BOOKINGS {
        string bookingId PK
        string patientId FK
        string userId
        string scanType
        string bodyPart
        string hospitalId FK
        string hospitalName
        timestamp date
        string time
        string status "pending/completed"
        string notes
        timestamp createdAt
    }

    RADIOLOGY_SCHEDULES {
        string docId PK
        string hospitalId FK
        object schedule "day-wise configuration"
        timestamp updatedAt
    }

    SCHEDULES {
        string docId PK
        string doctorId FK
        object schedule "Monday-Sunday slots"
        timestamp updatedAt
    }

    TREATMENTS {
        string docId PK
        string patientId FK
        string hospitalId FK
        string hospitalName
        string doctorId FK
        string doctorName
        string type "General/Surgical/etc"
        string diagnosis
        string treatmentPlan
        string medications
        string notes
        string reportImageBase64
        string appointmentId FK
        timestamp createdAt
    }

    TREATMENT_PLANS {
        string docId PK
        string patientId FK
        string description
        string medications
        string doctorId FK
        string doctorName
        string hospitalId FK
        string hospitalName
        timestamp createdAt
    }

    MEDICAL_RECORDS {
        string docId PK
        string patientId FK
        string type "treatment/appointment/plan"
        string source "hospital/doctor"
        string diagnosis
        string symptoms
        string doctorName
        string hospitalName
        timestamp date
        timestamp createdAt
    }
```

---

## 🗄️ Database Collections Overview

### **Primary Collections** (9 main collections)

#### 1. **accounts** - User Account Management
- **Purpose**: Central authentication and role management
- **Role Types**: `patient`, `hospital`, `admin`, `doctor`
- **Key Fields**:
  - `role`: Determines user type and access level
  - `hospitalName`: For hospital accounts
  - `availableScans`: Array of radiology services offered
  - `status`: Account activation status

#### 2. **patients** - Patient Profiles
- **Purpose**: Store patient demographic and medical information
- **Relationships**: 
  - Linked to `accounts` via hospitalId
  - Parent to appointments, treatments, radiology bookings
- **Key Fields**:
  - `patientId`: Unique identifier
  - `hospitalId`: Assigned hospital reference
  - `medicalHistory`: Consolidated medical background

#### 3. **doctors** - Doctor Profiles & Schedules
- **Purpose**: Manage doctor information and availability
- **Relationships**:
  - Employed by `hospitals` (via hospitalId)
  - Associated with `accounts` for authentication
  - Has many `appointments` and `treatments`
- **Key Fields**:
  - `specialization`: Medical specialty
  - `consultationFee`: Appointment cost
  - `schedule`: Nested object with day-wise time slots
  - `status`: Active/inactive status

#### 4. **hospitals** / **accounts** (Hospital Role)
- **Purpose**: Hospital administration and services
- **Relationships**:
  - Employs `doctors`
  - Hosts `appointments`
  - Provides `radiology_bookings`
- **Key Fields**:
  - `availableScans`: Radiology services array
  - `radiologySchedule`: Time slot configuration per day
  - `status`: Operational status

#### 5. **appointments** - Doctor Appointments
- **Purpose**: Track patient-doctor appointment bookings
- **Relationships**:
  - Belongs to `patients`
  - With `doctors`
  - At `hospitals`
- **Key Fields**:
  - `appointmentDate`: Scheduled date
  - `appointmentTime`: Time slot (e.g., "10:00 AM")
  - `status`: scheduled/completed/cancelled
  - `consultationFee`: Fee paid
  - `paymentStatus`: Payment tracking

#### 6. **radiology_appointments** (radiologyBookings)
- **Purpose**: Radiology scan bookings
- **Relationships**:
  - For `patients`
  - At `hospitals` with radiology services
- **Key Fields**:
  - `scanType`: X-Ray, CT Scan, MRI, Ultrasound, etc.
  - `bodyPart`: Body area to scan
  - `date`: Appointment date
  - `time`: Time slot
  - `status`: pending/completed

#### 7. **treatments** - Medical Treatments
- **Purpose**: Record diagnoses and treatment plans
- **Relationships**:
  - For `patients`
  - By `doctors`
  - At `hospitals`
- **Key Fields**:
  - `diagnosis`: Medical diagnosis
  - `treatmentPlan`: Treatment description
  - `medications`: Prescribed medicines
  - `type`: Treatment category
  - `reportImageBase64`: Optional image data

#### 8. **treatment_plans** - Ongoing Care Plans
- **Purpose**: Long-term treatment and medication plans
- **Relationships**:
  - For `patients`
  - Created by `doctors`
- **Key Fields**:
  - `description`: Plan overview
  - `medications`: Medication list
  - `hospitalName`: Source hospital

#### 9. **medical_records** - Consolidated History
- **Purpose**: Unified view of patient medical history
- **Relationships**:
  - Aggregated from treatments, appointments, plans
  - For `patients`
- **Key Fields**:
  - `type`: Source type (treatment/appointment/plan)
  - `source`: Origin (hospital/doctor)
  - `diagnosis`: Medical condition
  - `symptoms`: Patient symptoms

---

## 🔗 Relationship Details

### **One-to-Many Relationships**

| Parent Entity | Child Entity | Cardinality | Description |
|--------------|--------------|-------------|-------------|
| ACCOUNTS | PATIENTS | 1:N | One account manages multiple patients |
| ACCOUNTS | DOCTORS | 1:N | One hospital account employs multiple doctors |
| PATIENTS | APPOINTMENTS | 1:N | One patient books multiple appointments |
| PATIENTS | TREATMENTS | 1:N | One patient receives multiple treatments |
| PATIENTS | RADIOLOGY_BOOKINGS | 1:N | One patient requests multiple scans |
| DOCTORS | APPOINTMENTS | 1:N | One doctor attends multiple appointments |
| DOCTORS | TREATMENTS | 1:N | One doctor prescribes multiple treatments |
| HOSPITALS | DOCTORS | 1:N | One hospital employs multiple doctors |
| HOSPITALS | APPOINTMENTS | 1:N | One hospital hosts multiple appointments |
| HOSPITALS | RADIOLOGY_BOOKINGS | 1:N | One hospital provides multiple radiology services |

### **Many-to-One Relationships**

| Child Entity | Parent Entity | Cardinality | Description |
|--------------|--------------|-------------|-------------|
| APPOINTMENTS | PATIENTS | N:1 | Many appointments belong to one patient |
| APPOINTMENTS | DOCTORS | N:1 | Many appointments with one doctor |
| APPOINTMENTS | HOSPITALS | N:1 | Many appointments at one hospital |
| TREATMENTS | PATIENTS | N:1 | Many treatments for one patient |
| TREATMENTS | DOCTORS | N:1 | Many treatments by one doctor |
| RADIOLOGY_BOOKINGS | PATIENTS | N:1 | Many bookings for one patient |

---

## 📋 Entity Attribute Legend

### **Data Types Used**
- `string`: Text data (names, descriptions, IDs)
- `timestamp`: Date/time values
- `double`: Numeric decimal values (fees)
- `object`: Nested JSON objects (schedules)
- `string[]`: Array of strings
- `boolean`: True/false values

### **Common Field Patterns**
- **PK**: Primary Key (unique document ID)
- **FK**: Foreign Key (reference to another entity)
- **createdAt**: Auto-generated timestamp on creation
- **updatedAt**: Auto-updated timestamp on modification

---

## 🎯 Key Business Rules

### **1. User Account Hierarchy**
```
ACCOUNTS (root authentication)
    ├── PATIENTS (patient role)
    ├── DOCTORS (doctor role, linked to hospital)
    └── HOSPITALS (hospital/admin role)
```

### **2. Appointment Booking Flow**
```
PATIENT → selects → DOCTOR → at → HOSPITAL → creates → APPOINTMENT
```

### **3. Treatment Workflow**
```
PATIENT → books → APPOINTMENT → with → DOCTOR → creates → TREATMENT
                                                    ↓
                                            TREATMENT_PLAN
```

### **4. Radiology Service Flow**
```
PATIENT → requests → RADIOLOGY_BOOKING → at → HOSPITAL
                                              ↓
                                      (must have scan in availableScans)
```

### **5. Schedule Management**
```
DOCTOR → configures → SCHEDULE → defines → available time slots
HOSPITAL → configures → RADIOLOGY_SCHEDULE → defines → scan time slots
```

---

## 🔍 Query Patterns

### **Common Firestore Queries**

#### Find all appointments for a patient:
```javascript
appointments.where('patientId', '==', patientId)
            .orderBy('createdAt', 'desc')
```

#### Find doctors by hospital:
```javascript
doctors.where('hospitalId', '==', hospitalId)
       .where('status', '==', 'active')
```

#### Find available time slots:
```javascript
// Get doctor's configured schedule
doctorDoc.schedule[dayOfWeek].timeSlots

// Subtract booked appointments
appointments.where('doctorId', '==', doctorId)
            .where('date', '==', selectedDate)
```

#### Find hospitals with specific scan:
```javascript
hospitals.where('availableScans', 'array-contains', 'MRI Scan')
         .where('status', '==', 'active')
```

---

## 📊 Data Flow Diagram

```
┌─────────────┐
│   PATIENT   │
└──────┬──────┘
       │
       ├──────────────────┐
       │                  │
       ▼                  ▼
┌─────────────┐    ┌──────────────┐
│ APPOINTMENT │    │ RADIOLOGY    │
│             │    │ BOOKING      │
└──────┬──────┘    └──────┬───────┘
       │                  │
       ▼                  ▼
┌─────────────┐    ┌──────────────┐
│   DOCTOR    │    │  HOSPITAL    │
└──────┬──────┘    └──────┬───────┘
       │                  │
       ▼                  ▼
┌─────────────┐    ┌──────────────┐
│ TREATMENT   │    │  SCHEDULE    │
│     PLAN    │    │ CONFIGURATION│
└─────────────┘    └──────────────┘
```

---

## 🏗️ Architecture Notes

### **Firestore Structure**
- **Document-based**: NoSQL database with collection/document structure
- **Denormalization**: Some data duplication for performance (e.g., hospitalName in appointments)
- **Subcollections**: Not used; flat structure for easier querying
- **Indexes**: Custom indexes defined in `firestore.indexes.json` for complex queries

### **Data Consistency**
- **Client-side transactions**: Used for multi-step operations
- **Server timestamps**: `FieldValue.serverTimestamp()` for consistency
- **Status tracking**: All entities have status fields for lifecycle management

### **Security Considerations**
- **Role-based access**: Controlled via `accounts.role` field
- **Hospital isolation**: Data filtered by `hospitalId`
- **Patient privacy**: Medical records access restricted to authorized users

---

## 📝 Version Information

- **Diagram Version**: 1.0
- **Last Updated**: March 28, 2026
- **Project**: Health Connect
- **Database**: Firebase Cloud Firestore
- **Framework**: Flutter 3.10.7+

---

**Generated from codebase analysis** ✅  
**Total Entities**: 11  
**Total Relationships**: 24  
**Primary Collections**: 9

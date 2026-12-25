enum State : uint8_t { ST_OFF, ST_WAITING, ST_BALANCING, ST_DIRTEST };
TL State state=ST_OFF; TL const char* NOT=""; TL uint32_t SAAT=0; inline uint32_t millis(){return SAAT;}
TL float acc[3],gyro[3],gyroBias[3]; TL bool gyroOk=true,mpuReady=true,yatsin=false,savePending=false; TL int mpuMiss=0,mpuSame=0; TL uint32_t i2cErrors=0;
const int MAX_MISS=20,MAX_SAME=40; inline bool readMpu(){return true;} inline void calibrateGyroStep(){} inline void setupChanged(){} inline void loadSettings(){}
struct { void unut(){} } eldiven; TL uint8_t kaynak=0; TL bool eldivenSuruyor=false,eldivenNotr=false,otoBasla=false;
TL uint32_t uprightSince=0,limitSince=0,testUntil=0,findStart=0,paramRev=0; TL float findSum=0; TL int findN=0,calN=0; TL bool unsaved=false;
const float BASE_DRIVE_DIR=1,BASE_TURN_DIR=-1; 
TL Yanasma yanas; TL bool irState[3];

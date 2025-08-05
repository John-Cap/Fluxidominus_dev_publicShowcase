
from datetime import datetime
import json
import os
import time

from pytz import utc

from config.data.hardcoded_tele_templates import HardcodedTeleKeys
from core.Control.Commands import Delay
from core.Data.parametres.reaction_parametres import Flowrate, Temp
from core.UI.ScriptGenerator import FlowChemAutomation
from core.Data.database import TimeSeriesDatabaseMongo
from core.Fluids.FlowPath import FlowOrigin, StaticMixer
from core.Optimization.optimization_rig import OptimizationRig
from config.data.brokers_and_topics import MqttTopics
from core.Communication.plutter import MqttService
from core.UI.parsing.ParseFluxidominusProcedure import ScriptParser
from core.Utils.subprocessing import FdSubprocess
# Create an instance of MQTTTemperatureUpdater#
# updater = MqttService(brokerAddress="pta-smartlab.csir.co.za",dbHost="pta-smartlab.csir.co.za")
updater = MqttService(brokerAddress="146.64.129.34",dbHost="pta-smartlab.csir.co.za",port=11883)
updater.connectDb=True
updater.orgId="309930"
thread = updater.start()
time.sleep(2)

###########################################################
#Package for MongoDB
host = "pta-smartlab.csir.co.za"
port = 27017
database_name = "Pharma"
collection_name = "pharma-data"
metadata={"location": "Room 101", "type": "Demo_Data"}

#Start
tsDb = TimeSeriesDatabaseMongo(host, port, database_name, collection_name)
tsDb.start(orgId="309930",labNotebookBaseRef="309930_wjbonnet_ISOVAL_NaOH")
tsDb.pause()

###########################################################

client = updater.client
updater.armed=True

fdpDecoder = updater.fdpDecoder
automation = FlowChemAutomation()

_reportSleep=5
_reportDelay=Delay(_reportSleep)

parser=None
procedure=None

#Ping database delay
mySqlPngDelay=30;
lstPngTime=time.time();
runOptimization=False
noTestDetails=True

########################################################################
#Optimizer rig
#rig=OptimizationRig(updater,host="146.64.91.174")
rig=OptimizationRig(updater,host="pta-smartlab.csir.co.za")
rig.initRig()
while not rig.client.is_connected():
    time.sleep(1)
    
while not updater.reqOptimization:
    time.sleep(0.25)

#Debug
# toUiInfo=ToUiInfo(updater)

fdSubprocess = FdSubprocess()
baseDir = os.path.dirname(os.path.abspath(__file__))
evaluatorDir = os.path.join(baseDir, 'OPTIMIZATION_TEMP', 'Evaluator')
optimizerDir = os.path.join(baseDir, 'OPTIMIZATION_TEMP', 'Summit')

# pid1 = fdSubprocess.spawnExternalMain(evaluatorDir)
# pid2 = fdSubprocess.spawnExternalMain(optimizerDir)

# Wait for flowsketch #######################
path=updater.flowSystem.flowpath
path.reset()

print("Waiting for flowsketch to be set")
while not path.terminiMapped:
    time.sleep(1)
    
#############################################

#Wait until both evaluator and optimizer initialized:
print('Waiting for optimizer/evaluator to initialize')
while not (rig.evaluatorInit and rig.optimizerInit):
    if not rig.evaluatorInit:
        rig.pingEvaluator()
    if not rig.optimizerInit:
        rig.pingOptimizer()
    time.sleep(5)

rig.setGoSummit(False)
time.sleep(1)

# TODO - Define devices (Get from optimization settings)
device1 = "hotcoil1"
device2 = "vapourtecR4P1700"

# TODO - Define tweakable parameters (Get from optimization settings)
tempParam = Temp(
    "temperature",
    associatedCommand="temp",
    ranges=[
        updater.optimizationReqSettings["selectedParameters"]["Temperature"]
    ]
)
flowrateParam1 = Flowrate(
    "flowrateA",
    associatedCommand="pafr",
    ranges=[
        updater.optimizationReqSettings["selectedParameters"]["Flowrate"]
    ]
)
flowrateParam2 = Flowrate(
    "flowrateB",
    associatedCommand="pbfr",
    ranges=[
        updater.optimizationReqSettings["selectedParameters"]["Flowrate"]
    ]
)

# Register devices
rig.registerDevice(device1)
rig.registerDevice(device2)

# Register tweakable parameters to the devices
rig.registerTweakableParam(device1, tempParam)
rig.registerTweakableParam(device2, flowrateParam1)
rig.registerTweakableParam(device2, flowrateParam2)

for _x in rig.reactionParametres.getAllTweakables():
    print([_x.name,_x.getRanges()[0]])

########################################################################

#TODO - Smarter way to manage this:
updater.currTestlistId=None
updater.currTestrunId=None

print("WJ - Waiting for script")
updater.dataQueue.dataPoints=[] #Pasop!
updater.abort=False

# updater.databaseOperations.mongoDb.currZeroTime=None

# Main loop!
rig.optimise(objTarget=0.90)
goTime=time.time()
while True:

    scanDone=False #TODO - temp
    rig.resetEvaluator()
    time.sleep(1.5)
    
    while updater.script=="" and not rig.terminate:
        # dbConnection ping
        if updater.connectDb:
            if time.time() - lstPngTime > mySqlPngDelay:
                if updater.databaseOperations.mySqlDb.connection.is_connected():
                    lstPngTime=time.time();
                    #print('mySQL db pinged!');
                else:
                    print('mySQL db ping not answered!');
                    updater.databaseOperations.mySqlDb.connect();
                    time.sleep(0.5);
        #
        time.sleep(0.1)
    
    if rig.terminate:
        # toUiInfo.push((f"Optimisation terminated with objective score {round(rig.objectiveScore*100)}! Optimisation took {round((time.time() - goTime)/60)} minutes."),"optPageComment")
        print(f"Optimisation terminated with objective score {round(rig.objectiveScore*100)}! Optimisation took {round((time.time() - goTime)/60)} minutes.")
        exit()
        
    if updater.abort:
        print('WJ - Testrun aborted!')
        if updater.runTest:
            updater.runTest=False
        updater.abort=False
        continue
    
    try:

        parser = ScriptParser(updater.script, client)
        procedure = parser.createProcedure(updater.fdpDecoder)

        print('#######')
        print('WJ - Script parsed successfully.')
        print('#######')
        
        updater.script=""
        
        runOptimization=True

    except:
        print("Script parsing error!")
        rig.setGoSummit(False)
        rig.setGoEvaluator(False)
        runOptimization=False
        updater.script=""
        continue
    
    ###############################################################################
    #TODO - wait for coil to heat up/cool down
    start=time.time()
    temp=rig.lastRecommendedVal["temperature"]
    fr=rig.lastRecommendedVal["flowrate"]
    res=rig.resTime
    print(f"Virtual residence time: {res}")
    
    updater.client.publish(topic="debug/temp",payload=json.dumps({"debugTemp":temp}))
    updater.client.publish(topic="debug/fr",payload=json.dumps({"debugFlowrate":fr}))
    
    while not "subflow/hotcoil1/tele" in updater.lastMsgFromTopic:
        time.sleep(0.25)
    currTemp=HardcodedTeleKeys.getTeleVal(updater.lastMsgFromTopic["subflow/hotcoil1/tele"],"temp")
    updater.client.publish("subflow/hotcoil1/cmnd",json.dumps({"deviceName":"hotcoil1","inUse":True, "connDetails":{"ipCom" : {"addr": "192.168.1.213", "port": 81}}, "settings": {"command":"SET","temp":temp}}))
    #Push through cooling solvent?
    if currTemp > temp:
        # updater.client.publish(topic="debug/fr",payload=json.dumps({"debugFlowrate":4}))
        print(f"Cooling hotcoil from {currTemp} deg to {temp} deg!")
        
        debugMessage=f"Cooling hotcoil from {round(currTemp)} deg to {round(temp)} deg!"
        # toUiInfo.push(debugMessage,"optPageComment")
        
        # updater.client.publish("subflow/vapourtecR4P1700/cmnd",json.dumps({'deviceName': 'vapourtecR4P1700', 'inUse': True, 'connDetails': {'ipCom': {'addr': '192.168.1.51', 'port': 43344}}, 'settings': {'command': 'SET', 'subDevice': 'PumpAFlowRate', 'value': 2}}))
        # updater.client.publish("subflow/vapourtecR4P1700/cmnd",json.dumps({'deviceName': 'vapourtecR4P1700', 'inUse': True, 'connDetails': {'ipCom': {'addr': '192.168.1.51', 'port': 43344}}, 'settings': {'command': 'SET', 'subDevice': 'PumpBFlowRate', 'value': 2}}))
        # updater.client.publish("subflow/vapourtecR4P1700/cmnd",json.dumps({'deviceName': 'vapourtecR4P1700', 'inUse': True, 'connDetails': {'ipCom': {'addr': '192.168.1.51', 'port': 43344}}, 'settings': {'command': 'SET', 'subDevice': 'valveASR', 'value': False}}))
        # updater.client.publish("subflow/vapourtecR4P1700/cmnd",json.dumps({'deviceName': 'vapourtecR4P1700', 'inUse': True, 'connDetails': {'ipCom': {'addr': '192.168.1.51', 'port': 43344}}, 'settings': {'command': 'SET', 'subDevice': 'valveBSR', 'value': False}}))
    else:
        
        debug=f"Hotcoil heating up from {round(currTemp)} deg to {round(temp)} deg."
        # toUiInfo.push(debug,"optPageComment")
        print(f"Hotcoil heating up from {currTemp} deg to {temp} deg.")
    wait=True
    tempReportDelay=time.time()
    while wait:
        if time.time() - tempReportDelay > 15:
            tempReportDelay=time.time()
            
            debugMessage={
                "debugInfo":{"optPageComment":f"Current hotcoil temp: {currTemp}"}
            }
            updater.publish(MqttTopics.getUiTopic("optOut"),json.dumps({"optInfo":debugMessage}))
            print(f"Curr hotcoil temp: {currTemp}")
        if abs(temp - currTemp) < 4:
            print("Target temperature reached!")
            wait=False
        else:
            time.sleep(1)
            currTemp=HardcodedTeleKeys.getTeleVal(updater.lastMsgFromTopic["subflow/hotcoil1/tele"],"temp")
    #Adjust scan time!!!
    updater.client.publish(topic="debug/fr",payload=json.dumps({"debugFlowrate":fr}))
    shift=time.time() - start
    rig.startScanAt=rig.startScanAt + shift
    rig.endScanAt=rig.endScanAt + shift

    mixer=None
    origin=None
    for x in path.segments:
        if isinstance(x,FlowOrigin):
            x.setFlowrate(fr)
            origin=x
        if isinstance(x,StaticMixer):
            mixer=x

    path.publishUI=True
    path.pullFromComp(mixer)
    slug=mixer.dispense(2)
    
    time.sleep(2)
    path.publishSlugTrackingInfo(slug,path.currTerminus)
    
    rig.startScanAt=time.time() + (path.getEta(mixer,path.currTerminus))
    print(f"Starting scan in {(path.getEta(mixer,path.currTerminus))/60} minutes")
    rig.endScanAt=rig.startScanAt + 60
    print(f"Scan ends in {((rig.endScanAt)/60)} minutes")
    scanUpdateStamp=time.time()
    ########################################################################################################
    
    while runOptimization and rig.optimizing:
        ##################################  
        #Recommendation phase
        
        if time.time() - scanUpdateStamp > 30:
            
            print(f"Starting scan in {(rig.startScanAt - time.time())/60} minutes")
            scanUpdateStamp=time.time()
        
        #dbConnection ping
        if updater.connectDb:
            if time.time() - lstPngTime > mySqlPngDelay:
                if updater.databaseOperations.mySqlDb.connection.is_connected():
                    lstPngTime=time.time();
                    #print('mySQL db pinged!');
                else:
                    print('mySQL db ping not answered!');
                    updater.databaseOperations.mySqlDb.connect();
                    time.sleep(0.5);
                    
        if not procedure.currConfig is None:
            if len(procedure.currConfig.commands) == 0:
                procedure.next()
                if procedure.currConfig is None:
                    print("Procedure complete")
                    #updater.abort = True
                else:
                    print("Next procedure!")
            else:
                procedure.currConfig.sendMQTT(waitForDelivery=True,debugDelaySkip=True)
            
        if not scanDone:
            if not rig.scanning and rig.startScanAt < time.time():
                rig.scanning=True
                
                debugMessage={
                    "debugInfo":{"optPageComment":"Yield evaluation starting!"}
                }
                updater.publish(MqttTopics.getUiTopic("optOut"),json.dumps({"optInfo":debugMessage}))
                print("Yield evaluation starting!")
            elif rig.scanning and rig.endScanAt < time.time():
                rig.scanning=False
                scanDone=True
                
                debugMessage={
                    "debugInfo":{"optPageComment":"Yield evaluation ended!"}
                }
                updater.publish(MqttTopics.getUiTopic("optOut"),json.dumps({"optInfo":debugMessage}))
                print("Yield evaluation ended!")
            
        if updater.irAvailable:
            updater.irAvailable=False
            if rig.scanning:
                rig.client.publish(
                    rig.topicEvalOut,
                    json.dumps(
                    {
                        "goEvaluator":True,
                        "scan":updater.IR
                    }
                    )
                )
            else:
                rig.client.publish(
                    rig.topicEvalOut,
                    json.dumps(
                    {
                        "goEvaluator":False,
                        "scan":updater.IR
                    }
                    )
                )
                    
        
        if updater.connectDb:
            if (_reportDelay.elapsed() and updater.logData) and not noTestDetails:
                if len(updater.dataQueue.dataPoints) != 0:
                    updater.databaseOperations.mongoDb.insertDataPoints(updater.dataQueue.toDict())
                    updater.dataQueue.dataPoints=[]
                _reportDelay=Delay(_reportSleep)

        time.sleep(0.15)

        ##################################
        #Evaluation phase
                
    # #TODO - in own thread
    
    if updater.connectDb:
        if updater.logData and not noTestDetails:
            if len(updater.dataQueue.dataPoints) != 0:
                updater.databaseOperations.mongoDb.insertDataPoints(updater.dataQueue.toDict())
                updater.dataQueue.dataPoints=[]
            updater.databaseOperations.setStopTime(updater.currTestrunId)

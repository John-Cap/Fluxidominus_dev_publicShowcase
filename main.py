
from datetime import datetime
import json
import time

from pytz import utc

from core.Control.Commands import Delay
from core.UI.ScriptGenerator import FlowChemAutomation
from core.Communication.plutter import MqttService
from core.UI.parsing.ParseFluxidominusProcedure import ScriptParser

# Create an instance of MQTTTemperatureUpdater#
updater = MqttService(brokerAddress="146.64.129.34",dbHost="pta-smartlab.csir.co.za",port=11883)
#updater = MqttService(broker_address="146.64.91.174")
thread = updater.start()
time.sleep(2)

###########################################################

client = updater.client

fdpDecoder = updater.fdpDecoder
automation = FlowChemAutomation()

_reportSleep=5
_reportDelay=Delay(_reportSleep)

parser=None
procedure=None

################################
#Signed in?
print("WJ - Awaiting sign-in")
updater.authenticator.mqttService=updater
updater.authenticator.user.orgId="309930"

while not updater.authenticator.signedIn:
    time.sleep(0.2)
print("Signed in!")

################################
#Database flags
noTestDetails=False

#Ping database delay
mySqlPngDelay=30;
lstPngTime=time.time();
updater.arm()
# Main loop!
while True:
    #TODO - Smarter way to manage this:
    updater.currTestlistId=None
    updater.currTestrunId=None
    #Send back test not started confirmation
    updater.publish("ui/dbCmnd/ret",json.dumps({"runTest":False}))

    print("WJ - Waiting for script")
    updater.dataQueue.dataPoints=[] #Pasop!
    updater.abort=False
    #And notify backend
    updater.runTest=False
    updater.registeredTeleDevices={}
    updater.script=""
    updater.databaseOperations.mongoDb.currZeroTime=None
    
    while updater.script=="" and not updater.abort:
        #dbConnection ping
        if time.time() - lstPngTime > mySqlPngDelay:
            if updater.databaseOperations.mySqlDb.connection.is_connected():
                lstPngTime=time.time();
                print('mySQL db pinged!');
            else:   
                print('mySQL db ping not answered!');
                updater.databaseOperations.mySqlDb.connect();
                time.sleep(0.5);
        #
        time.sleep(0.1)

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

    except:
        print("Script parsing error!")
        continue
    
    #Wait for go
    print('WJ - Waiting for go command')
    while (not updater.runTest) and (not updater.abort):
        #dbConnection ping
        if time.time() - lstPngTime > mySqlPngDelay:
            if updater.databaseOperations.mySqlDb.connection.is_connected():
                lstPngTime=time.time();
                print('mySQL db pinged!');
            else:
                print('mySQL db ping not answered!');
                updater.databaseOperations.mySqlDb.connect();
                time.sleep(0.5);
        #
        time.sleep(0.1)

    if updater.abort:
        print('WJ - Testrun aborted!')
        if updater.runTest:
            updater.runTest=False
            updater.abort=False
        continue

    if updater.currTestlistId != None  and updater.currTestrunId != None:
        print('WJ - currTestlistId and currTestrunId accepted.')
        noTestDetails=False
        updater.zeroTime=datetime.now(utc) #Start experiment time
        updater.databaseOperations.mongoDb.currZeroTime=None #Start experiment time
        updater.databaseOperations.setZeroTime(updater.currTestrunId)
        print(f"WJ - Set zerotime for testrun entry {updater.currTestrunId}!")
    else:
        noTestDetails=True
        print('WJ - No test details!')
        
    print('WJ - Here we go!')

    #
    #Inform UI of test start and provide zerotime
    #
    _zt=updater.databaseOperations.mongoDb.currZeroTime
    updater.publish("ui/dbCmnd/ret",json.dumps(
        {
            "runTest":True,
            "datetime":_zt
        })
    )
    
    # updater.publish(
    #     topic="ui/dbCmnd/in",payload=json.dumps({
    #         "instructions":{
    #             "function":"handleStreamRequest",
    #             "params":{
    #                 "id":"hotcoil1_temp",
    #                 "labNotebookBaseRef":updater.currLabNotebookBaseRef,
    #                 "runNr":5,
    #                 "timeWindow":10000,
    #                 "deviceName":"hotcoil1",
    #                 "setting":"temp"
    #             }
    #         }
    #     }))
    # updater.publish(
    #     topic="ui/dbCmnd/in",payload=json.dumps({
    #         "instructions":{
    #             "function":"handleStreamRequest",
    #             "params":{
    #                 "id":"vapourtecR4P1700_pressA",
    #                 "labNotebookBaseRef":updater.currLabNotebookBaseRef,
    #                 "runNr":5,
    #                 "timeWindow":10000,
    #                 "deviceName":"vapourtecR4P1700",
    #                 "setting":'pressA'
    #             }
    #         }
    #     }))
    # updater.publish(
    #     topic="ui/dbCmnd/in",payload=json.dumps({
    #         "instructions":{
    #             "function":"handleStreamRequest",
    #             "params":{
    #                 "id":"vapourtecR4P1700_pressB",
    #                 "labNotebookBaseRef":updater.currLabNotebookBaseRef,
    #                 "runNr":5,
    #                 "timeWindow":10000,
    #                 "deviceName":"vapourtecR4P1700",
    #                 "setting":'pressB'
    #             }
    #         }
    #     }))
    # updater.publish(
    #     topic="ui/dbCmnd/in",payload=json.dumps({
    #         "instructions":{
    #             "function":"handleStreamRequest",
    #             "params":{
    #                 "id":"vapourtecR4P1700_pressSystem",
    #                 "labNotebookBaseRef":updater.currLabNotebookBaseRef,
    #                 "runNr":5,
    #                 "timeWindow":10000,
    #                 "deviceName":"vapourtecR4P1700",
    #                 "setting":"pressSys"
    #             }
    #         }
    #     }))
    
    while (not updater.abort):
        #dbConnection ping
        if time.time() - lstPngTime > mySqlPngDelay:
            if updater.databaseOperations.mySqlDb.connection.is_connected():
                lstPngTime=time.time();
                print('mySQL db pinged!');
            else:
                print('mySQL db ping not answered!');
                updater.databaseOperations.mySqlDb.connect();
                time.sleep(0.5);
        #
        if len(procedure.currConfig.commands) == 0:
            procedure.next()
            if procedure.currConfig is None:
                print("Procedure complete")
                updater.abort = True
            else:
                print("Next procedure!")
        else:
            procedure.currConfig.sendMQTT(waitForDelivery=True)
            
        if (_reportDelay.elapsed() and updater.logData) and not noTestDetails:
            if len(updater.dataQueue.dataPoints) != 0:
                updater.databaseOperations.mongoDb.insertDataPoints(updater.dataQueue.toDict())
                updater.dataQueue.dataPoints=[]
            _reportDelay=Delay(_reportSleep)

        time.sleep(0.15)
        